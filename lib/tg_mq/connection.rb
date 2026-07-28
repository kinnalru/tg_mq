require 'timeouter'
require 'monitor'

module TgMq
  class Connection
    attr_reader :logger

    def initialize(logger: TgMq.config.logger)
      @logger = TgMq.setup_logger(logger).tagged(self.class)

      @mx = Monitor.new
      @stopped = false
      @threads = []
    end

    def enqueue_message(data, &cb)
      raise NotImplementedError
    end

    def stopped?
      @stopped
    end

    def close(&cb)
      raise NotImplementedError
    end

    def stop(timeout = 2)
      return if @stopped

      close

      @stopped = true

      if wait_for_termination(timeout)
        true
      else
        @threads.each(&:kill)
        false
      end
    end

    def wait_for_termination(timeout = 0)
      Timeouter.run(timeout) do |t|
        return true if @threads.all? do |thread|
          thread.join(t.left)
        end
      end
    end

    def receive!
      raise 'Unable to receive message: connection is stopped' if stopped?

      subscribe! do |line|
        return line
      end
    end

    def subscribe!
      raise 'Unable to subscribe: connection is stopped' if stopped?

      raise NotImplementedError
    end
  end
end
