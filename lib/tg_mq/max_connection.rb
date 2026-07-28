require 'base64'
require 'max_bot_api'

module TgMq
  class MaxConnection < Connection
    def initialize(itoken:, otoken:, channel:, logger: TgMq.config.logger)
      super(logger: logger)

      @itoken = itoken
      @otoken = otoken
      @channel = channel.to_i

      @buffer = Buffer.new

      @output_client = ::MaxBotApi::Client.new(token: @otoken)
      @output_shaper = OutputShaper.new(chunk_size: 3800)

      @input_client = ::MaxBotApi::Client.new(token: @itoken)
      @input_shaper = InputShaper.new(logger: logger)

      # Max API allows 2 messages per second to a single chat
      @delay = 0.55
      $r = 0

      @threads << start_sender(@output_shaper, @output_client, @delay)
    end

    def enqueue_message(data, &cb)
      raise 'Unable to enqueue message: connection is stopped' if stopped?

      logger.debug("Enqueue message of #{data.size} bytes")
      @buffer.push(data, &cb)
    end

    def close(&cb)
      puts "c1"
      @buffer.close(&cb)
      puts "c2"
      @input_client.http_client.close
      puts "c3"
    end

    def stop(timeout = 2)
      puts "stop1"
      return if @stopped

      puts "stop2"

      @output_shaper.stop
      puts "stop3"

      super
      puts "stop4"
    end

    def subscribe!(&block)
      raise 'Unable to subscribe: connection is stopped' if stopped?

      @input_client.each_update(types: ['message_created']) do |update|
        message = update[:message]
        next unless message

        recipient = message[:recipient] || {}
        chat_id = recipient[:chat_id]
        next unless chat_id == @channel

        text = message.dig(:body, :text).to_s
        logger.debug "Receive raw: [#{text.first(15)}...] of #{text.size} bytes"

        if (data = @input_shaper.pushdata(text))
          decoded = Base64.strict_decode64(data)
          logger.debug "Receive payload[#{decoded.last(5)}]: of #{decoded.size} bytes"
          block.call(decoded)
        end
      end
    end

    private

    def start_sender(output_shaper, client, delay)
      next_send_at = Time.at(0)

      Thread.new(output_shaper, client) do |c, b|
        until @stopped
          break if @stopped
          next(sleep 1) if Time.now < next_send_at

          chunk = @buffer.pop(timeout: 1)
          break if @stopped
          next(sleep 1) if chunk.nil?

          @output_shaper.enqueue_data(chunk) do |*args|
            (chunk.instance_variable_get('@_cbs') || []).each do |cb|
              cb.call(*args)
            end
          end

          frame = c.deq(timeout: 1)
          break if @stopped
          next(sleep 1) if frame.nil?

          logger.debug "Sending frame [#{frame.id}] of #{frame.data.size} bytes..."

          response = max_retry do
            msg = ::MaxBotApi::Builders::MessageBuilder.new
              .set_chat(@channel)
              .set_text(frame.data)
              .set_notify(false)
            b.messages.send_with_result(msg)
          end

          raise 'Unable to send message' unless response.is_a?(Hash) && response[:body]

          message_id = response[:body][:mid]

          pin_response = max_retry do
            b.chats.pin_message(chat_id: @channel, message_id: message_id)
          end

          begin
            frame.callback&.call(pin_response)
          rescue StandardError
            nil
          end

          next_send_at = Time.now + delay
        end
      rescue StandardError => e
        logger.error e.inspect
        raise
      end
    end

    def max_retry
      yield
    rescue ::MaxBotApi::ApiError => e
      if e.code == 429
        logger.warn "Retry packet send in #{@delay} seconds..."
        sleep @delay
        retry
      end

      raise
    end
  end
end
