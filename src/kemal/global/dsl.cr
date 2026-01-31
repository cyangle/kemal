# Kemal DSL is defined here and it's baked into global scope.
#
# The DSL currently consists of:
#
# - get post put patch delete options
# - WebSocket(ws)
# - before_*
# - error
module Kemal
  module DSL
    include Kemal::Helpers

    HTTP_METHODS   = %w[get post put patch delete options]
    FILTER_METHODS = %w[get post put patch delete options all]

    {% for method in HTTP_METHODS %}
      def {{ method.id }}(path : String, &block : HTTP::Server::Context -> _)
        Kemal.application.{{ method.id }}(path, &block)
      end
    {% end %}

    def ws(path : String, &block : HTTP::WebSocket, HTTP::Server::Context ->)
      Kemal.application.ws(path, &block)
    end

    # Defines an error handler to be called when route returns the given HTTP status code
    def error(status_code : Int32, &block : HTTP::Server::Context, Exception -> _)
      Kemal.application.error(status_code, &block)
    end

    # Defines an error handler to be called when the given exception is raised
    def error(exception : Exception.class, &block : HTTP::Server::Context, Exception -> _)
      Kemal.application.error(exception, &block)
    end

    # All the helper methods available are:
    #  - before_all, before_get, before_post, before_put, before_patch, before_delete, before_options
    #  - after_all, after_get, after_post, after_put, after_patch, after_delete, after_options
    {% for type in ["before", "after"] %}
      {% for method in FILTER_METHODS %}
        def {{ type.id }}_{{ method.id }}(path : String = "*", &block : HTTP::Server::Context -> _)
          Kemal.application.{{ type.id }}_{{ method.id }}(path, &block)
        end

        def {{ type.id }}_{{ method.id }}(paths : Array(String), &block : HTTP::Server::Context -> _)
          Kemal.application.{{ type.id }}_{{ method.id }}(paths, &block)
        end
      {% end %}
    {% end %}

    # Mounts a router at the given path prefix.
    # All routes defined in the router will be prefixed with the given path.
    #
    # ```
    # api = Kemal::Router.new
    # api.get "/users" do |env|
    #   "users"
    # end
    #
    # mount "/api/v1", api
    # # Result: GET /api/v1/users
    # ```
    def mount(path : String, router : Kemal::Router)
      Kemal.application.mount(path, router)
    end

    # Mounts a router without additional prefix.
    #
    # ```
    # api = Kemal::Router.new
    # api.get "/users" do |env|
    #   "users"
    # end
    #
    # mount api
    # # Result: GET /users
    # ```
    def mount(router : Kemal::Router)
      Kemal.application.mount(router)
    end

    # Adds given `Kemal::Handler` to handlers chain.
    # There are 6 handlers by default and all the custom handlers
    # goes between the first 5 and the last `Kemal::RouteHandler`.
    #
    # - `Kemal::InitHandler`
    # - `Kemal::LogHandler`
    # - `Kemal::HeadRequestHandler`
    # - `Kemal::ExceptionHandler`
    # - `Kemal::StaticFileHandler`
    # - Here goes custom handlers
    # - `Kemal::RouteHandler`
    def add_handler(handler : HTTP::Handler)
      Kemal.config.add_handler handler
    end

    def add_handler(handler : HTTP::Handler, position : Int32)
      Kemal.config.add_handler handler, position
    end

    # Sets public folder from which the static assets will be served.
    #
    # By default this is `/public` not `src/public`.
    def public_folder(path : String)
      Kemal.config.public_folder = path
    end

    # Logs the output via `logger`.
    # This is the built-in `Kemal::LogHandler` by default which uses STDOUT.
    @[Deprecated("Use standard library Log")]
    def log(message : String)
      logger = Kemal.config.logger?
      if logger
        logger.write "#{message}\n"
      else
        Log.info { message }
      end
    end

    # Enables / Disables logging.
    # This is enabled by default.
    #
    # ```
    # logging false
    # ```
    def logging(status : Bool)
      Kemal.config.logging = status
    end

    # This is used to replace the built-in `Kemal::LogHandler` with a custom logger.
    #
    # A custom logger must inherit from `Kemal::BaseLogHandler` and must implement
    # `call(context)`, `write(message)` methods.
    #
    # ```
    # class MyCustomLogger < Kemal::BaseLogHandler
    #   def call(context)
    #     puts "I'm logging some custom stuff here."
    #     call_next(context) # => This calls the next handler
    #   end
    #
    #   # This is used from `log` method.
    #   def write(message)
    #     STDERR.puts message # => Logs the output to STDERR
    #   end
    # end
    # ```
    #
    # Now that we have a custom logger here's how we use it
    #
    # ```
    # logger MyCustomLogger.new
    # ```
    @[Deprecated("Use standard library Log")]
    def logger(logger : Kemal::BaseLogHandler)
      Kemal.config.logger = logger
    end

    # Enables / Disables static file serving.
    # This is enabled by default.
    #
    # ```
    # serve_static false
    # ```
    #
    # Static server also have some advanced customization options like `dir_listing` and
    # `gzip`.
    #
    # ```
    # serve_static {"gzip" => true, "dir_listing" => false}
    # ```
    def serve_static(status : (Bool | Hash))
      Kemal.config.serve_static = status
    end

    # Configures an `HTTP::Server::Response` to compress the response
    # output, either using gzip or deflate, depending on the `Accept-Encoding` request header.
    #
    # Disabled by default.
    def gzip(status : Bool = false)
      add_handler HTTP::CompressHandler.new if status
    end

    # Adds headers to `Kemal::StaticFileHandler`. This is especially useful for `CORS`.
    #
    # ```
    # static_headers do |env, filepath, filestat|
    #   if filepath =~ /\.html$/
    #     env.response.headers.add("Access-Control-Allow-Origin", "*")
    #   end
    #   env.response.headers.add("Content-Size", filestat.size.to_s)
    # end
    # ```
    def static_headers(&headers : HTTP::Server::Context, String, File::Info ->)
      Kemal.config.static_headers = headers
    end
  end
end
