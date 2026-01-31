module Kemal
  class Application
    getter config : Config
    getter route_handler : RouteHandler
    getter websocket_handler : WebSocketHandler
    getter filter_handler : FilterHandler

    def initialize(@config : Config = Config.new, @route_handler : RouteHandler = RouteHandler.new(@config), @websocket_handler : WebSocketHandler = WebSocketHandler.new, @filter_handler : FilterHandler = FilterHandler.new(@config))
    end

    def self.instance
      Kemal.application
    end

    # HTTP_METHODS defined in dsl.cr usually, but we can hardcode here or share constant
    {% for method in %w[get post put patch delete options] %}
      def {{ method.id }}(path : String, &block : HTTP::Server::Context -> _)
        raise Kemal::Exceptions::InvalidPathStartException.new({{ method }}, path) unless Kemal::Utils.path_starts_with_slash?(path)
        @route_handler.add_route({{ method }}.upcase, path, &block)
      end
    {% end %}

    def ws(path : String, &block : HTTP::WebSocket, HTTP::Server::Context ->)
      raise Kemal::Exceptions::InvalidPathStartException.new("ws", path) unless Kemal::Utils.path_starts_with_slash?(path)
      @websocket_handler.add_route path, &block
    end

    def error(status_code : Int32, &block : HTTP::Server::Context, Exception -> _)
      @config.add_error_handler status_code, &block
    end

    def error(exception : Exception.class, &block : HTTP::Server::Context, Exception -> _)
      @config.add_exception_handler exception, &block
    end

    {% for type in ["before", "after"] %}
      {% for method in %w[get post put patch delete options all] %}
        def {{ type.id }}_{{ method.id }}(path : String = "*", &block : HTTP::Server::Context -> _)
          @filter_handler.{{ type.id }}({{ method }}.upcase, path, &block)
        end

        def {{ type.id }}_{{ method.id }}(paths : Array(String), &block : HTTP::Server::Context -> _)
          paths.each do |path|
            @filter_handler.{{ type.id }}({{ method }}.upcase, path, &block)
          end
        end
      {% end %}
    {% end %}

    def mount(path : String, router : Kemal::Router)
      router.register_routes(path, self)
    end

    def mount(router : Kemal::Router)
      router.register_routes("", self)
    end

    def run(port : Int32? = nil, args = ARGV, trap_signal : Bool = true, &)
      Kemal::CLI.new args
      @config.setup(@route_handler, @websocket_handler)
      @config.port = port if port

      # Test environment doesn't need to have signal trap and logging.
      if @config.env != "test"
        setup_404
        setup_trap_signal if trap_signal
      end

      server = @config.server ||= HTTP::Server.new(@config.handlers)

      @config.running = true

      yield @config

      # Abort if block called `Kemal.stop` (or application stop?)
      return if !@config.running

      if @config.env != "test"
        if !server.each_address { |_| break true }
          {% if flag?(:without_openssl) %}
            server.bind_tcp(@config.host_binding, @config.port)
          {% else %}
            if ssl = @config.ssl
              server.bind_tls(@config.host_binding, @config.port, ssl)
            else
              server.bind_tcp(@config.host_binding, @config.port)
            end
          {% end %}
        end
      end

      Kemal.display_startup_message(@config, server)

      server.listen if @config.env != "test"
    end
    
    # Overloads for run
    def run(port : Int32?, args = ARGV, trap_signal : Bool = true)
      run(port, args, trap_signal) { |_| }
    end

    def run(args = ARGV, trap_signal : Bool = true)
      run(nil, args: args, trap_signal: trap_signal)
    end

    def run(args = ARGV, &block)
      run(nil, args: args, trap_signal: true, &block)
    end

    def stop
      raise "#{@config.app_name} is already stopped. Cannot stop an already stopped server." if !@config.running
      if server = @config.server
        server.close unless server.closed?
        @config.running = false
      else
        raise "Cannot stop #{@config.app_name}: server instance is not set. Please ensure Kemal.run has been called before calling Kemal.stop."
      end
    end

    private def setup_404
      unless @config.error_handlers.has_key?(404)
        error 404 do
          render_404
        end
      end
    end

    private def setup_trap_signal
      Process.on_terminate do
        Log.info { "#{@config.app_name} is going to take a rest!" } if @config.shutdown_message
        stop
        exit
      end
    end
  end
end
