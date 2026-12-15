///|
priv struct GetGlobalTrending {
  first : Int32
  after : KitsuNullableJson[String]
} derive(ToJson)

///|
async fn GetGlobalTrending::execute(
  self : GetGlobalTrending,
) -> Result[Json, @types.Error_] {
  @logging.log(
    @logging.Level::DEBUG,
    GRAPHQL_LOG_CONTEXT,
    "Executing GlobalTrending query.",
  )
  let query : String =
    #|query GlobalTrending($first: Int!, $after: String) {
    #|  globalTrending(mediaType: ANIME, first: $first, after: $after) {
    #|    nodes {
    #|      ... on Anime {
    #|        id
    #|        titles { canonical original romanized translated alternatives localized }
    #|        description(locales: ["en", "en_us", "en_jp", "ja_jp"])
    #|        posterImage { original { url } }
    #|        subtype
    #|        ageRating
    #|      }
    #|    }
    #|    pageInfo { hasNextPage endCursor }
    #|  }
    #|}
  GraphQLRequest::new(query, self).send_cached(
    "trending",
    CACHE_TTL_TRENDING_MS,
  )
}

///|
priv struct GetAnimeByStatus {
  status : String
  first : Int32
  after : KitsuNullableJson[String]
} derive(ToJson)

///|
async fn GetAnimeByStatus::execute(
  self : GetAnimeByStatus,
) -> Result[Json, @types.Error_] {
  @logging.log(
    @logging.Level::DEBUG,
    GRAPHQL_LOG_CONTEXT,
    "Executing AnimeByStatus query.",
  )
  let query : String =
    #|query AnimeByStatus($status: ReleaseStatusEnum!, $first: Int!, $after: String) {
    #|  animeByStatus(status: $status, first: $first, after: $after) {
    #|    nodes {
    #|      id
    #|      titles { canonical original romanized translated alternatives localized }
    #|      description(locales: ["en", "en_us", "en_jp", "ja_jp"])
    #|      posterImage { views(names: ["medium", "small"]) { name url } original { url } }
    #|      subtype
    #|      ageRating
    #|    }
    #|    pageInfo { hasNextPage endCursor }
    #|  }
    #|}
  GraphQLRequest::new(query, self).send_cached("status", CACHE_TTL_STATUS_MS)
}

///|
priv struct KitsuGlobalTrendingDataJson {
  global_trending : KitsuConnectionJson[Json]
} derive(FromJson(fields(global_trending(rename="globalTrending"))))

///|
priv struct KitsuAnimeByStatusDataJson {
  anime_by_status : KitsuConnectionJson[KitsuSeriesJson]
} derive(FromJson(fields(anime_by_status(rename="animeByStatus"))))

///|
pub async fn get_trending_anime(
  first : Int32,
  cursor : String?,
) -> Result[@types.SeriesPage, @types.Error_] {
  let operation = GetGlobalTrending::{
    first,
    after: KitsuNullableJson::from_option(cursor),
  }
  operation
  .execute()
  .bind(json => {
    let data : KitsuGlobalTrendingDataJson = match decode_response(json) {
      Ok(data) => data
      Err(error) => return Err(error)
    }
    data.global_trending
    .paginate(cursor, node => {
      let series : KitsuSeriesJson = @json.from_json(node) catch {
        _ => return None
      }
      if series.is_r18() {
        None
      } else {
        Some(series.into_nero())
      }
    })
    .map(page => {
      let (series, cursor) = page
      @types.SeriesPage::{ series, cursor, }
    })
  })
}

///|
pub async fn get_anime_by_status(
  status : String,
  cursor : String?,
) -> Result[@types.SeriesPage, @types.Error_] {
  let operation = GetAnimeByStatus::{
    status,
    first: PAGE_SIZE,
    after: KitsuNullableJson::from_option(cursor),
  }
  operation
  .execute()
  .bind(json => {
    let data : KitsuAnimeByStatusDataJson = match decode_response(json) {
      Ok(data) => data
      Err(error) => return Err(error)
    }
    data.anime_by_status
    .paginate(cursor, item => {
      if item.is_r18() {
        None
      } else {
        Some(item.into_nero())
      }
    })
    .map(page => {
      let (series, cursor) = page
      @types.SeriesPage::{ series, cursor, }
    })
  })
}
