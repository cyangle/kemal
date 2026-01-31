module Kemal
  VERSION = {{ `shards version "#{__DIR__}"`.chomp.stringify }}

  # Stores all the configuration options for a Kemal application.
  # It's a singleton and you can access it like.
  #
  # ```
  # Kemal.config
  # ```
  class Config
    {% if flag?(:without_openssl) %}
      @ssl : Bool?
    {% else %}
      @ssl : OpenSSL::SSL::Context::Server?
    {% end %}

    property app_name, host_binding, ssl, port, env, public_folder, logging, running
    property always_rescue, server : HTTP::Server?, extra_options, shutdown_message
    property serve_static : (Bool | Hash(String, Bool))
    property static_headers : (HTTP::Server::Context, String, File::Info ->)?
    property? powered_by_header : Bool = true
    property max_route_cache_size : Int32
    property max_request_body_size : Int32

    property route_handler : Kemal::RouteHandler?
    property websocket_handler : Kemal::WebSocketHandler?

    @handlers : Array(HTTP::Handler)
    @custom_handlers : Array(Tuple(Int32?, HTTP::Handler))
    @filter_handlers : Array(HTTP::Handler)
    @error_handlers : Hash(Int32, Proc(HTTP::Server::Context, Exception, String))
    @exception_handlers : Hash(Exception.class, Proc(HTTP::Server::Context, Exception, String))

    def initialize
      @app_name = "Kemal"
      @host_binding = "0.0.0.0"
      @port = 3000
      @env = ENV["KEMAL_ENV"]? || "development"
      @serve_static = {"dir_listing" => false, "gzip" => true, "dir_index" => false}
      @public_folder = "./public"
      @logging = true
      @logger = nil
      @error_handler = nil
      @always_rescue = true
      @router_included = false
      @default_handlers_setup = false
      @running = false
      @shutdown_message = true
      @handler_position = 0
      @max_route_cache_size = 1024
      @max_request_body_size = 8 * 1024 * 1024 # 8MB
      @handlers = [] of HTTP::Handler
      @custom_handlers = [] of Tuple(Int32?, HTTP::Handler)
      @filter_handlers = [] of HTTP::Handler
      @error_handlers = {} of Int32 => Proc(HTTP::Server::Context, Exception, String)
      @exception_handlers = {} of Exception.class => Proc(HTTP::Server::Context, Exception, String)
    end

    @[Deprecated("Use standard library Log")]
    def logger
      @logger || NullLogHandler.new
    end

    # :nodoc:
    def logger?
      @logger
    end

    @[Deprecated("Use standard library Log")]
    def logger=(logger : Kemal::BaseLogHandler)
      @logger = logger
    end

    def scheme
      ssl ? "https" : "http"
    end

    def clear
      @powered_by_header = true
      @router_included = false
      @handler_position = 0
      @default_handlers_setup = false
      @max_route_cache_size = 1024
      @max_request_body_size = 8 * 1024 * 1024
      @handlers.clear
      @custom_handlers.clear
      @filter_handlers.clear
      @error_handlers.clear
    end

    def handlers
      @handlers
    end

    def handlers=(handlers : Array(HTTP::Handler))
      clear
      @handlers.replace(handlers)
    end

    def add_handler(handler : HTTP::Handler)
      @custom_handlers << {nil, handler}
    end

    def add_handler(handler : HTTP::Handler, position : Int32)
      @custom_handlers << {position, handler}
    end

    def add_filter_handler(handler : HTTP::Handler)
      @filter_handlers << handler
    end

    def filter_handlers
      @filter_handlers
    end

    # Returns the defined error handlers for HTTP status codes
    def error_handlers
      @error_handlers
    end

    # Adds an error handler for the given HTTP status code
    def add_error_handler(status_code : Int32, &handler : HTTP::Server::Context, Exception -> _)
      @error_handlers[status_code] = ->(context : HTTP::Server::Context, error : Exception) { handler.call(context, error).to_s }
    end

    # Returns the defined error handlers for exceptions
    def exception_handlers
      @exception_handlers
    end

    # Adds an error handler for the given exception
    def add_exception_handler(exception : Exception.class, &handler : HTTP::Server::Context, Exception -> _)
      @exception_handlers[exception] = ->(context : HTTP::Server::Context, error : Exception) { handler.call(context, error).to_s }
    end

    def extra_options(&@extra_options : OptionParser ->)
    end

    def setup(route_handler : HTTP::Handler, websocket_handler : HTTP::Handler)
      unless @default_handlers_setup && @router_included
        @route_handler = route_handler.as(Kemal::RouteHandler)
        @websocket_handler = websocket_handler.as(Kemal::WebSocketHandler)
        setup_init_handler
        setup_log_handler
        setup_head_request_handler
        setup_error_handler
        setup_static_file_handler
        setup_custom_handlers
        setup_filter_handlers
        @default_handlers_setup = true
        @router_included = true
        @handlers.insert(@handlers.size, websocket_handler)
        @handlers.insert(@handlers.size, route_handler)
      end
    end

    private def setup_init_handler
      @handlers.insert(@handler_position, Kemal::InitHandler.new(self))
      @handler_position += 1
    end


    private def setup_log_handler
      return unless @logging

      log_handler = @logger || Kemal::RequestLogHandler.new

      @handlers.insert(@handler_position, log_handler)
      @handler_position += 1
    end

    private def setup_head_request_handler
      @handlers.insert(@handler_position, Kemal::HeadRequestHandler::INSTANCE)
      @handler_position += 1
    end

    private def setup_error_handler
      if @always_rescue
        handler = @error_handler ||= Kemal::ExceptionHandler.new
        @handlers.insert(@handler_position, handler)
        @handler_position += 1
      end
    end

    private def setup_static_file_handler
      if @serve_static.is_a?(Hash)
        @handlers.insert(@handler_position, Kemal::StaticFileHandler.new(@public_folder))
        @handler_position += 1
      end
    end

    private def setup_custom_handlers
      @custom_handlers.each do |ch0, ch1|
        position = ch0
        @handlers.insert (position || @handler_position), ch1
        @handler_position += 1
      end
    end

    private def setup_filter_handlers
      @filter_handlers.each do |handler|
        @handlers.insert(@handler_position, handler)
      end
    end
  end
end
