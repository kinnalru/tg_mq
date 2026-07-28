require 'monitor'

module TgMq
  class Buffer
    RAW_MAX_SIZE = 3057

    def initialize(chunk_size: RAW_MAX_SIZE, size: 10)
      @buffer = ''
      @chunk_size = chunk_size

      @ready = SizedQueue.new(size)
      @mx = Monitor.new
      @cbs = []
    end

    def push(data, &cb)
      chunks = []
      @mx.synchronize do
        @buffer += data
        @cbs << cb

        while @buffer.size >= @chunk_size
          chunks << @buffer.slice!(0...@chunk_size)
          chunks.last.instance_variable_set('@_cbs', @cbs.slice!(0..-1))
        end
      end

      chunks.each do |chunk|
        @ready.push(chunk)
      end
    end

    def pop(timeout: 1)
      @mx.synchronize do
        return @buffer.empty? ? nil : @buffer.slice!(0..-1) if @ready.empty?
      end

      @ready.pop(timeout: timeout)
    end

    def close(&cb)
      chunk = nil
      @mx.synchronize do
        chunk = @buffer unless @buffer.empty?
        chunk&.instance_variable_set('@_cbs', @cbs)
        @buffer = ''
        @cbs = []
      end

      @ready.push(chunk) if chunk

      chunk = TgMq::Frame::CLOSE_MSG
      chunk.instance_variable_set('@_cbs', [cb])
      @ready.push(chunk)
    end
  end
end
