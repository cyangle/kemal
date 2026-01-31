{% if compare_versions(Crystal::VERSION, "0.35.0-0") >= 0 && !flag?(:without_zlib) %}
  require "compress/deflate"
  require "compress/gzip"
{% end %}
require "mime"

module Kemal
  module Helpers
    # Helper for easily modifying response headers.
    # This can be used to modify a response header with the given hash.
    #
    # ```
    # def call(env)
    #   headers(env, {"X-Custom-Header" => "This is a custom value"})
    # end
    # ```
    def headers(env : HTTP::Server::Context, additional_headers : Hash(String, String))
      env.response.headers.merge!(additional_headers)
    end

    # Send a file with given path and base the mime-type on the file extension
    # or default `application/octet-stream` mime_type.
    #
    # ```
    # send_file env, "./path/to/file"
    # ```
    #
    # Optionally you can override the mime_type
    #
    # ```
    # send_file env, "./path/to/file", "image/jpeg"
    # ```
    #
    # Also you can set the filename and the disposition
    #
    # ```
    # send_file env, "./path/to/file", filename: "image.jpg", disposition: "attachment"
    # ```
    def send_file(env : HTTP::Server::Context, path : String, mime_type : String? = nil, *, filename : String? = nil, disposition : String? = nil)
      # Fallback to global config if context doesn't have it (e.g. in specs without InitHandler)
      config = env.kemal_config || Kemal.config 
      serve_static_config = config.serve_static
      
      file_path = File.expand_path(path, Dir.current)
      mime_type ||= MIME.from_filename(file_path, "application/octet-stream")
      env.response.content_type = mime_type
      env.response.headers["Accept-Ranges"] = "bytes"
      env.response.headers["X-Content-Type-Options"] = "nosniff"
      minsize = 860 # http://webmasters.stackexchange.com/questions/31750/what-is-recommended-minimum-object-size-for-gzip-performance-benefits ??
      request_headers = env.request.headers
      filesize = File.size(file_path)
      filestat = File.info(file_path)
      attachment(env, filename, disposition)

      config.static_headers.try(&.call(env, file_path, filestat))

      File.open(file_path) do |file|
        if env.request.method == "GET" && env.request.headers.has_key?("Range")
          next multipart(file, env)
        end

        {% if flag?(:without_zlib) %}
          env.response.content_length = filesize
          IO.copy(file, env.response)
        {% else %}
          condition = serve_static_config.is_a?(Hash) && serve_static_config["gzip"]? == true && filesize > minsize && Kemal::Utils.zip_types(file_path)
          if condition && request_headers.includes_word?("Accept-Encoding", "gzip")
            env.response.headers["Content-Encoding"] = "gzip"
            {% if compare_versions(Crystal::VERSION, "0.35.0-0") >= 0 %}
              Compress::Gzip::Writer.open(env.response) do |deflate|
                IO.copy(file, deflate)
              end
            {% else %}
              Gzip::Writer.open(env.response) do |deflate|
                IO.copy(file, deflate)
              end
            {% end %}
          elsif condition && request_headers.includes_word?("Accept-Encoding", "deflate")
            env.response.headers["Content-Encoding"] = "deflate"
            {% if compare_versions(Crystal::VERSION, "0.35.0-0") >= 0 %}
              Compress::Deflate::Writer.open(env.response) do |deflate|
                IO.copy(file, deflate)
              end
            {% else %}
              Flate::Writer.open(env.response) do |deflate|
                IO.copy(file, deflate)
              end
            {% end %}
          else
            env.response.content_length = filesize
            IO.copy(file, env.response)
          end
        {% end %}
      end
      return
    end

    # Send a file with given data and default `application/octet-stream` mime_type.
    #
    # ```
    # send_file env, data_slice
    # ```
    #
    # Optionally you can override the mime_type
    #
    # ```
    # send_file env, data_slice, "image/jpeg"
    # ```
    #
    # Also you can set the filename and the disposition
    #
    # ```
    # send_file env, data_slice, filename: "image.jpg", disposition: "attachment"
    # ```
    def send_file(env : HTTP::Server::Context, data : Slice(UInt8), mime_type : String? = nil, *, filename : String? = nil, disposition : String? = nil)
      mime_type ||= "application/octet-stream"
      env.response.content_type = mime_type
      env.response.content_length = data.bytesize
      attachment(env, filename, disposition)
      env.response.write data
    end

    private def multipart(file, env : HTTP::Server::Context)
      # See http://httpwg.org/specs/rfc7233.html
      fileb = file.size
      ranges = parse_ranges(env.request.headers["Range"]?, fileb)

      if ranges.empty?
        env.response.content_length = fileb
        env.response.status_code = 200 # Range not satisfiable
        IO.copy(file, env.response)
        return
      end

      if ranges.size == 1
        # Single range - send as regular partial content
        startb, endb = ranges[0]
        content_length = 1_i64 + endb - startb
        env.response.status_code = 206
        env.response.content_length = content_length
        env.response.headers["Accept-Ranges"] = "bytes"
        env.response.headers["Content-Range"] = "bytes #{startb}-#{endb}/#{fileb}"

        file.seek(startb)
        IO.copy(file, env.response, content_length)
      else
        # Multiple ranges - send as multipart/byteranges
        boundary = "kemal-#{Random::Secure.hex(16)}"
        env.response.content_type = "multipart/byteranges; boundary=#{boundary}"
        env.response.status_code = 206
        env.response.headers["Accept-Ranges"] = "bytes"

        ranges.each do |start_byte, end_byte|
          env.response.print "--#{boundary}\r\n"
          env.response.print "Content-Type: #{env.response.headers["Content-Type"]}\r\n"
          env.response.print "Content-Range: bytes #{start_byte}-#{end_byte}/#{fileb}\r\n"
          env.response.print "\r\n"

          file.seek(start_byte)
          IO.copy(file, env.response, 1_i64 + end_byte - start_byte)
          env.response.print "\r\n"
        end
        env.response.print "--#{boundary}--\r\n"
      end
    end

    private def parse_ranges(range_header : String?, file_size : Int64) : Array({Int64, Int64})
      return [] of {Int64, Int64} unless range_header

      ranges = [] of {Int64, Int64}
      return ranges unless range_header.starts_with?("bytes=")

      range_header[6..].split(",").each do |range|
        if match = range.match /(\d{1,})-(\d{0,})/
          startb = match[1].to_i64 { 0_i64 }
          endb = match[2].to_i64 { 0_i64 }
          endb = file_size - 1 if endb == 0

          if startb < endb && endb < file_size
            ranges << {startb, endb}
          end
        end
      end

      ranges
    end

    # Set the Content-Disposition to "attachment" with the specified filename,
    # instructing the user agents to prompt to save.
    private def attachment(env : HTTP::Server::Context, filename : String? = nil, disposition : String? = nil)
      disposition = "attachment" if disposition.nil? && filename
      if disposition && filename
        env.response.headers["Content-Disposition"] = "#{disposition}; filename=\"#{File.basename(filename)}\""
      end
    end

    # This file contains the built-in view templates that Kemal uses.
    # Currently it contains templates for 404 and 500 error codes.

    def render_404
      <<-HTML
        <!DOCTYPE html>
        <html>
        <head>
          <style type="text/css">
          body { text-align:center;font-family:helvetica,arial;font-size:22px;
            color:#888;margin:20px}
          img { max-width: 579px; width: 100%; }
          #c {margin:0 auto;width:500px;text-align:left}
          </style>
        </head>
        <body>
          <h2>Kemal doesn't know this way.</h2>
          <svg id="svg" version="1.1" width="400" height="400" viewBox="0 0 400 400" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" ><g id="svgg"><path id="path0" d="M262.800 99.200 L 262.800 150.400 265.461 150.400 L 268.121 150.400 267.864 144.300 C 267.722 140.945,267.510 120.110,267.391 98.000 C 267.273 75.890,267.074 55.595,266.948 52.900 L 266.719 48.000 264.760 48.000 L 262.800 48.000 262.800 99.200 M160.800 290.800 C 160.800 291.301,161.224 291.301,162.000 290.800 C 162.485 290.486,162.428 290.411,161.700 290.406 C 161.205 290.403,160.800 290.580,160.800 290.800 M173.233 290.544 C 173.670 290.920,177.221 291.157,176.997 290.795 C 176.863 290.578,175.923 290.400,174.910 290.400 C 173.896 290.400,173.142 290.465,173.233 290.544 M217.600 290.800 C 217.600 291.269,217.907 291.269,219.000 290.800 C 219.709 290.495,219.675 290.453,218.700 290.428 C 218.095 290.413,217.600 290.580,217.600 290.800 M230.433 290.545 C 230.828 290.889,233.981 291.093,233.776 290.762 C 233.653 290.563,232.813 290.400,231.910 290.400 C 231.006 290.400,230.342 290.465,230.433 290.545 M179.600 291.600 C 180.376 292.101,180.800 292.101,180.800 291.600 C 180.800 291.380,180.395 291.203,179.900 291.206 C 179.172 291.211,179.115 291.286,179.600 291.600 M294.000 293.600 C 294.000 294.101,294.424 294.101,295.200 293.600 C 295.685 293.286,295.628 293.211,294.900 293.206 C 294.405 293.203,294.000 293.380,294.000 293.600 M103.478 295.766 C 104.095 296.297,104.674 296.658,104.764 296.569 C 104.980 296.353,103.182 294.800,102.716 294.800 C 102.518 294.800,102.860 295.235,103.478 295.766 M190.600 295.407 C 191.040 295.766,191.760 296.235,192.200 296.451 L 193.000 296.844 192.200 296.193 C 191.760 295.834,191.040 295.365,190.600 295.149 L 189.800 294.756 190.600 295.407 M203.100 295.503 C 201.482 296.507,201.758 296.916,203.400 295.947 C 204.170 295.493,204.800 295.049,204.800 294.960 C 204.800 294.638,204.174 294.837,203.100 295.503 M246.606 295.210 C 246.872 295.640,248.400...
        </body>
        </html>
        HTML
    end

    def render_500(context, exception, verbosity)
      context.response.content_type = "text/html"
      context.response.status_code = 500

      template = if verbosity
                   Kemal::ExceptionPage.new(context, exception).to_s
                 else
                   Kemal::ExceptionPage.for_production_exception
                 end

      context.response.print template
      context
    end
  end
end
