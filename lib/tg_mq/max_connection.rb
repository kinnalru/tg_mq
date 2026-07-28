require 'base64'

module TgMq
  class MaxConnection < Connection
    def initialize(itoken:, otoken:, channel:, logger: TgMq.config.logger)
      super(logger: logger)

      @itoken = itoken
      @otoken = otoken
      @channel = channel.to_i

      @buffer = Buffer.new

      @output_client = MaxClient.new(token: @otoken, chat_id: @channel)
      @output_shaper = OutputShaper.new(chunk_size: 3800)

      @input_client = MaxClient.new(token: @itoken, chat_id: @channel)
      @input_shaper = InputShaper.new(logger: logger)

      # Max API allows 2 messages per second to a single chat
      @delay = 0.55

      @threads << start_sender(@output_shaper, @output_client, @delay)

      @sended = Set.new
    end

    def enqueue_message(data, &cb)
      raise 'Unable to enqueue message: connection is stopped' if stopped?

      logger.debug("Enqueue message of #{data.size} bytes")
      @buffer.push(data, &cb)
    end

    def close(&cb)
      @buffer.close(&cb)
      @input_client.stop
      @output_client.stop
    end

    def stop(timeout = 2)
      return if @stopped

      @input_client.stop
      @output_client.stop

      @output_shaper.stop
      super
    end

    def subscribe!(&block)
      raise 'Unable to subscribe: connection is stopped' if stopped?

      marker = nil
      loop do
        break if @stopped

        any_updates = false
        result = @input_client.get_updates(limit: 90, timeout: 10, marker: marker, types: ['message_created']) do |text|
          any_updates = true
          id = text.try(:[], /tgw\[(\d+:\d+:\d+)\]/).try(:[], /\d+:\d+:\d+/)
          next if @sended.include?(id)

          if (data = @input_shaper.pushdata(text))
            decoded = Base64.strict_decode64(data)
            logger.debug "Receive payload[#{decoded.last(5)}]: of #{decoded.size} bytes"
            block.call(decoded)
          end
        end

        marker = result[:marker] if result && result[:marker]
        sleep 0.5 if any_updates
      rescue MaxClient::ApiError => e
        if e.code == 429
          logger.warn "Retry updates in #{@delay} seconds..."
          sleep @delay
          retry
        end

        raise
      rescue StandardError => e
        logger.error e.inspect
        logger.error e.backtrace
        sleep 1
      end
    end

    private

    def start_sender(output_shaper, client, delay)
      next_send_at = Time.at(0)

      Thread.new(output_shaper, client) do |_c, b|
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

          frame = @output_shaper.deq(timeout: 1)
          break if @stopped
          next(sleep 1) if frame.nil?

          logger.debug "Sending frame [#{frame.id}] of #{frame.data.size} bytes..."

          response = max_retry do
            @sended << frame.id
            b.send_message(chat_id: @channel, text: frame.data, notify: false)
          end

          puts response.inspect

          raise 'Unable to send message' unless response.is_a?(Hash) && response.dig(:message, :body)

          response.dig(:message, :body, :mid)

          # pin_response = max_retry do
          #   b.pin_message(chat_id: @channel, message_id: message_id)
          # end

          # puts pin_response.inspect

          begin
            frame.callback&.call(response)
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
    rescue MaxClient::ApiError => e
      if e.code == 429
        logger.warn "Retry packet send in #{@delay} seconds..."
        sleep @delay
        retry
      end

      raise
    end
  end
end
