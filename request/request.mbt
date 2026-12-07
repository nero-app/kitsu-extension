///|
const LOG_CONTEXT : String = "request"

///|
pub(all) enum RequestError {
  Http(@http.ErrorCode)
  InvalidUrl(String)
  InvalidHeader(String)
  Io(String)
  InvalidJson(String)
  TooManyRedirects
}

///|
/// HTTP methods exposed without leaking the generated WASI bindings.
pub(all) enum Method {
  Get
  Head
  Post
  Put
  Delete
  Connect
  Options
  Trace
  Patch
  Other(String)
} derive(Debug)

///|
pub extend Method with @debug.Debug::{to_repr}

///|
fn Method::to_wasi(self : Method) -> @http.Method {
  match self {
    Get => @http.Method::Get
    Head => @http.Method::Head
    Post => @http.Method::Post
    Put => @http.Method::Put
    Delete => @http.Method::Delete
    Connect => @http.Method::Connect
    Options => @http.Method::Options
    Trace => @http.Method::Trace
    Patch => @http.Method::Patch
    Other(value) => @http.Method::Other(value)
  }
}

///|
pub fn RequestError::message(self : RequestError) -> String {
  match self {
    Http(code) => "HTTP transport error: " + @debug.to_string(code)
    InvalidUrl(message) => message
    InvalidHeader(message) => message
    Io(message) => message
    InvalidJson(message) => message
    TooManyRedirects => "too many HTTP redirects"
  }
}

///|
pub(all) struct Response {
  status_code : UInt32
  headers : Array[(String, Bytes)]
  body : Bytes
}

///|
pub fn Response::header(self : Response, name : String) -> String? {
  let normalized = name.to_lower()
  for header in self.headers {
    if header.0.to_lower() == normalized {
      return Some(@utf8.decode_lossy(header.1))
    }
  }
  None
}

///|
pub fn Response::as_string(self : Response) -> Result[String, RequestError] {
  Ok(@utf8.decode(self.body)) catch {
    _ => Err(InvalidJson("response body is not valid UTF-8"))
  }
}

///|
pub fn Response::json(self : Response) -> Result[Json, RequestError] {
  let text = match self.as_string() {
    Ok(text) => text
    Err(error) => return Err(error)
  }
  Ok(@json.parse(text)) catch {
    _ => Err(InvalidJson("response body is not valid JSON"))
  }
}

///|
pub struct Request {
  method_ : Method
  url : String
  headers : Array[(String, String)]
  mut body : Bytes?
  mut follow_redirects : Bool
}

///|
pub fn Request::new(method_ : Method, url : String) -> Request {
  { method_, url, headers: [], body: None, follow_redirects: true, }
}

///|
pub fn Request::header(
  self : Request,
  name : String,
  value : String,
) -> Result[Request, RequestError] {
  if name.is_empty() {
    return Err(InvalidHeader("header name cannot be empty"))
  }
  self.headers.push((name, value))
  Ok(self)
}

///|
pub fn Request::body(self : Request, body : Bytes) -> Request {
  self.body = Some(body)
  self
}

///|
pub fn[T : ToJson] Request::with_json(self : Request, value : T) -> Request {
  self.headers.push(("Content-Type", "application/json; charset=UTF-8"))
  self.body(@utf8.encode(@json.to_json(value).stringify()))
}

///|
pub fn Request::follow_redirects(self : Request, enabled : Bool) -> Request {
  self.follow_redirects = enabled
  self
}

///|
pub async fn Request::send(self : Request) -> Result[Response, RequestError] {
  let mut url = self.url
  let method_name = @debug.to_string(self.method_)
  for redirects = 0; redirects < 6; redirects = redirects + 1 {
    @logging.log(
      @logging.Level::DEBUG,
      LOG_CONTEXT,
      "Requesting \{url} (\{method_name}, attempt \{redirects + 1}).",
    )
    let response = match self.execute(url) {
      Ok(response) => response
      Err(error) => {
        @logging.log(
          @logging.Level::ERROR,
          LOG_CONTEXT,
          "Request to \{url} failed: \{error.message()}.",
        )
        return Err(error)
      }
    }
    @logging.log(
      if response.status_code >= 400U {
        @logging.Level::WARN
      } else {
        @logging.Level::DEBUG
      },
      LOG_CONTEXT,
      "Received \{response.status_code} from \{url} (\{response.body.length()} bytes).",
    )
    let is_redirect = match response.status_code {
      301 | 302 | 303 | 307 | 308 => true
      _ => false
    }
    if !self.follow_redirects ||
      response.status_code < 300U ||
      response.status_code > 399U {
      if is_redirect && !self.follow_redirects {
        @logging.log(
          @logging.Level::DEBUG,
          LOG_CONTEXT,
          "Not following redirect (\{response.status_code}) from \{url}.",
        )
      }
      return Ok(response)
    }
    match response.header("Location") {
      Some(location) => {
        let destination = resolve_redirect(url, location)
        @logging.log(
          @logging.Level::DEBUG,
          LOG_CONTEXT,
          "Redirecting (\{response.status_code}) to \{destination}.",
        )
        url = destination
      }
      None => {
        if is_redirect {
          @logging.log(
            @logging.Level::WARN,
            LOG_CONTEXT,
            "Redirect (\{response.status_code}) from \{url} has no Location header.",
          )
        }
        return Ok(response)
      }
    }
  }
  @logging.log(
    @logging.Level::ERROR,
    LOG_CONTEXT,
    "Too many redirects while requesting \{self.url} (6 attempts).",
  )
  Err(TooManyRedirects)
}

///|
async fn Request::execute(
  self : Request,
  url : String,
) -> Result[Response, RequestError] {
  let (scheme, authority, path) = match split_url(url) {
    Ok(parts) => parts
    Err(error) => return Err(error)
  }
  let entries : Array[(String, FixedArray[Byte])] = []
  for header in self.headers {
    let value = @utf8.encode(header.1)
    entries.push((header.0, value[0:].to_fixedarray()))
  }
  if self.body is Some(body) {
    let length = @utf8.encode(body.length().to_string())
    entries.push(("Content-Length", length[0:].to_fixedarray()))
  }
  let fields = match @http.Fields::from_list(entries) {
    Ok(fields) => fields
    Err(_) => return Err(InvalidHeader("invalid HTTP headers"))
  }
  let contents : @async_core.Stream[Byte]? = match self.body {
    Some(body) => {
      @logging.log(
        @logging.Level::TRACE,
        LOG_CONTEXT,
        "Writing HTTP request body (\{body.length()} bytes).",
      )
      Some(
        @async_core.Stream::produce(async fn(sink) {
          let _ = sink.write_all_bytes(body[:])
        }),
      )
    }
    None => None
  }
  let trailers : @async_core.Future[Result[@http.Fields?, @http.ErrorCode]] = @async_core.Future::ready(
    Ok(None),
  )
  let (outgoing, req_done) = @http.Request::new(
    fields,
    contents,
    trailers,
    None,
  )
  guard outgoing.set_method(self.method_.to_wasi()) is Ok(_) else {
    outgoing.drop()
    req_done.drop()
    return Err(InvalidUrl("invalid HTTP method"))
  }
  guard outgoing.set_scheme(Some(scheme)) is Ok(_) else {
    outgoing.drop()
    req_done.drop()
    return Err(InvalidUrl("invalid URL scheme"))
  }
  guard outgoing.set_authority(Some(authority)) is Ok(_) else {
    outgoing.drop()
    req_done.drop()
    return Err(InvalidUrl("invalid URL authority"))
  }
  guard outgoing.set_path_with_query(Some(path)) is Ok(_) else {
    outgoing.drop()
    req_done.drop()
    return Err(InvalidUrl("invalid URL path"))
  }
  @logging.log(
    @logging.Level::TRACE,
    LOG_CONTEXT,
    "Sending HTTP request to \{authority}.",
  )
  let incoming = match @client.send(outgoing) {
    Ok(response) => response
    Err(error) => {
      req_done.drop()
      return Err(Http(error))
    }
  }
  req_done.drop()
  let status_code = incoming.get_status_code()
  let incoming_headers = incoming.get_headers()
  let headers : Array[(String, Bytes)] = []
  for header in incoming_headers.copy_all() {
    headers.push((header.0, Bytes::from_array(header.1)))
  }
  incoming_headers.drop()
  let (stream, res_trailers) = @http.Response::consume_body(
    incoming,
    @async_core.Future::ready(Ok(())),
  )
  let content = @buffer.Buffer(size_hint=65536)
  @logging.log(
    @logging.Level::TRACE,
    LOG_CONTEXT,
    "Reading HTTP response from \{authority}.",
  )
  for ;; {
    match stream.read(65536) {
      Some(chunk) => content.write_bytes(Bytes::from_array(chunk))
      None => break
    }
  }
  stream.drop()
  res_trailers.drop()
  Ok({ status_code, headers, body: content.to_bytes(), })
}

///|
fn split_url(
  url : String,
) -> Result[(@http.Scheme, String, String), RequestError] {
  let (scheme, rest) = if url.has_prefix("https://") {
    (@http.Scheme::Https, url[8:])
  } else if url.has_prefix("http://") {
    (@http.Scheme::Http, url[7:])
  } else {
    return Err(InvalidUrl(url))
  }
  match rest.find("/") {
    Some(index) =>
      Ok((scheme, rest[0:index].to_owned(), rest[index:].to_owned()))
    None => Ok((scheme, rest.to_owned(), "/"))
  }
}

///|
fn resolve_redirect(base : String, location : String) -> String {
  if location.has_prefix("http://") || location.has_prefix("https://") {
    return location
  }
  match split_url(base) {
    Ok((@http.Scheme::Https, authority, _)) => "https://" + authority + location
    Ok((@http.Scheme::Http, authority, _)) => "http://" + authority + location
    _ => location
  }
}
