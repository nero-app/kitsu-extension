///|
const CACHE_LOG_CONTEXT : String = "cache"

///|
const CACHE_TTL_SEARCH_MS : UInt32 = 600_000U

///|
const CACHE_TTL_TRENDING_MS : UInt32 = 900_000U

///|
const CACHE_TTL_EPISODES_MS : UInt32 = 1_800_000U

///|
const CACHE_TTL_STATUS_MS : UInt32 = 1_800_000U

///|
const CACHE_TTL_SERIES_MS : UInt32 = 3_600_000U

///|
async fn cache_get(key : String) -> Json? {
  let bucket = match @store.open("") {
    Ok(bucket) => bucket
    Err(_) => return None
  }
  defer bucket.drop()
  match bucket.get(key) {
    Ok(Some(bytes)) => {
      let json = @json.parse(@utf8.decode(Bytes::from_array(bytes))) catch {
        _ => {
          @logging.log(
            @logging.Level::WARN,
            CACHE_LOG_CONTEXT,
            "Ignoring corrupted cache entry for \{key}.",
          )
          return None
        }
      }
      @logging.log(
        @logging.Level::TRACE,
        CACHE_LOG_CONTEXT,
        "Cache hit for \{key}.",
      )
      Some(json)
    }
    Ok(None) | Err(_) => None
  }
}

///|
async fn cache_set(key : String, value : Json, ttl_ms : UInt32) -> Unit {
  let bucket = match @store.open("") {
    Ok(bucket) => bucket
    Err(_) => return
  }
  defer bucket.drop()
  let bytes = @utf8.encode(value.stringify()).to_fixedarray()
  match bucket.set(key, bytes, Some(ttl_ms)) {
    Ok(_) =>
      @logging.log(
        @logging.Level::TRACE,
        CACHE_LOG_CONTEXT,
        "Cached \{key} for \{ttl_ms}ms.",
      )
    Err(_) =>
      @logging.log(
        @logging.Level::WARN,
        CACHE_LOG_CONTEXT,
        "Could not write cache entry for \{key}.",
      )
  }
}
