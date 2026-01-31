module Kemal
  # Overload of `self.run` with the default startup logging.
  def self.run(port : Int32?, args = ARGV, trap_signal : Bool = true)
    application.run(port, args, trap_signal) { |_| }
  end

  # Overload of `self.run` without port.
  def self.run(args = ARGV, trap_signal : Bool = true)
    application.run(nil, args: args, trap_signal: trap_signal)
  end

  # Overload of `self.run` to allow just a block.
  def self.run(args = ARGV, &block : Kemal::Config -> _)
    application.run(nil, args: args, trap_signal: true, &block)
  end

  # The command to run a `Kemal` application.
  #
  # If *port* is not given Kemal will use `Kemal::Config#port`
  #
  # To use custom command line arguments, set args to nil
  #
  def self.run(port : Int32? = nil, args = ARGV, trap_signal : Bool = true, &block : Kemal::Config -> _)
    application.run(port, args, trap_signal, &block)
  end

  def self.display_startup_message(config, server)
    if config.env != "test"
      addresses = server.addresses.join ", " { |address| "#{config.scheme}://#{address}" }
      Log.info { "[#{config.env}] #{config.app_name} is ready to lead at #{addresses}" }
    else
      Log.info { "[#{config.env}] #{config.app_name} is running in test mode. Server not listening" }
    end
  end

  def self.stop
    application.stop
  end

  @@application : Application?

  def self.application
    @@application ||= Application.new(
      Config::INSTANCE,
      RouteHandler::INSTANCE,
      WebSocketHandler::INSTANCE,
      FilterHandler::INSTANCE
    )
  end
end
