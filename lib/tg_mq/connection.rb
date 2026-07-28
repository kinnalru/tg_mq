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
      puts " base stop1"
      return if @stopped

      close

      @stopped = true

      puts " base stop2"
      if wait_for_termination(timeout)
        puts " base stop3"
        true
      else
        puts " base stop4"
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

    def subscribe!(&block)
      raise 'Unable to subscribe: connection is stopped' if stopped?
      raise NotImplementedError
    end
  end
end
