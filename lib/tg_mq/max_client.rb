require 'net/http'
require 'json'
require 'uri'

module TgMq
  class MaxClient
    BASE_URL = 'https://platform-api2.max.ru'.freeze
    DEFAULT_VERSION = '1.2.5'.freeze

    class ApiError < StandardError
      attr_reader :code

      def initialize(code:, message:)
        @code = code
        super("Max API error #{code}: #{message}")
      end
    end

    def initialize(token:, chat_id:)
      @token = token
      @chat_id = chat_id
      @base_uri = URI.parse(BASE_URL)
    end

    # POST /messages
    def send_message(chat_id:, text:, notify: false)
      body = { text: text }
      TgMq.config.logger.debug "post messages (#{body})"
      request(:post, 'messages', query: { 'chat_id' => chat_id }, body: body)
    end

    # PUT /chats/{chatId}/pin
    def pin_message(chat_id:, message_id:)
      request(:put, "chats/#{chat_id}/pin", body: { 'message_id' => message_id })
    end

    # GET /updates
    def get_updates(limit: 100, timeout: 30, marker: nil, types: nil, &block)
      query = {}
      query['limit'] = limit if limit
      query['timeout'] = timeout if timeout
      query['marker'] = marker if marker
      query['types'] = Array(types).join(',') if types && !Array(types).empty?

      @thread = Thread.new do
        request(:get, 'updates', query: query, read_timeout: timeout.to_i + 10).tap do |result|
          updates = Array(result[:updates])

          updates.each do |update|
            break if @stopped

            message = update[:message]
            next unless message

            recipient = message[:recipient] || {}
            chat_id = recipient[:chat_id]
            next unless chat_id == @chat_id

            text = message.dig(:body, :text).to_s

            TgMq.config.logger.debug "Receive raw: [#{text.first(15)}...] of #{text.size} bytes"

            yield(text) if block_given?
          end
        end
      end
      @thread.value
    end

    def stop
      @stopped = true
      @thread&.kill
    end

    private

    def request(method, path, query: nil, body: nil, read_timeout: 30)
      uri = @base_uri.dup
      uri.path = "/#{path}"

      query_params = (query || {}).dup
      query_params['v'] = DEFAULT_VERSION
      uri.query = URI.encode_www_form(query_params)

      req = case method
            when :get    then Net::HTTP::Get.new(uri)
            when :post   then Net::HTTP::Post.new(uri)
            when :put    then Net::HTTP::Put.new(uri)
            when :delete then Net::HTTP::Delete.new(uri)
            else raise ArgumentError, "Unknown HTTP method: #{method}"
            end

      req['Authorization'] = @token
      req['User-Agent']    = 'tg_mq-max_client/1.0'

      if body
        req['Content-Type'] = 'application/json'
        req.body = JSON.generate(body)
      end

      @http = http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = true
      http.open_timeout = 10
      http.read_timeout = read_timeout

      response = http.request(req)
      handle_response(response)
    ensure
      http.finish if http&.started?
    end

    def handle_response(response)
      case response.code.to_i
      when 200
        parse_body(response)
      when 429
        raise ApiError.new(code: 429, message: 'Rate limited')
      else
        raise ApiError.new(code: response.code.to_i, message: response.body.to_s)
      end
    end

    def parse_body(response)
      return nil if response.body.nil? || response.body.empty?

      JSON.parse(response.body, symbolize_names: true)
    end
  end
end
