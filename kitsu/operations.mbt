///|
priv struct SearchAnime {
  title : String
  first : Int32
  after : KitsuNullableJson[String]
} derive(ToJson)

///|
async fn SearchAnime::execute(
  self : SearchAnime,
) -> Result[Json, @types.Error_] {
  @logging.log(
    @logging.Level::DEBUG,
    GRAPHQL_LOG_CONTEXT,
    "Executing SearchAnime query.",
  )
  let query : String =
    #|query SearchAnime($title: String!, $first: Int!, $after: String) {
    #|  searchAnimeByTitle(title: $title, first: $first, after: $after) {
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
  GraphQLRequest::new(query, self).send_cached("search", CACHE_TTL_SEARCH_MS)
}

///|
priv struct GetAnimeInfo {
  id : String
} derive(ToJson)

///|
async fn GetAnimeInfo::execute(
  self : GetAnimeInfo,
) -> Result[Json, @types.Error_] {
  @logging.log(
    @logging.Level::DEBUG,
    GRAPHQL_LOG_CONTEXT,
    "Executing AnimeInfo query.",
  )
  let query : String =
    #|query AnimeInfo($id: ID!) {
    #|  findAnimeById(id: $id) {
    #|    id
    #|    titles { canonical original romanized translated alternatives localized }
    #|    description(locales: ["en", "en_us", "en_jp", "ja_jp"])
    #|    posterImage { original { url } }
    #|    subtype
    #|  }
    #|}
  GraphQLRequest::new(query, self).send_cached("info", CACHE_TTL_SERIES_MS)
}

///|
priv struct GetAnimeRelated {
  id : String
  first : Int32
  after : KitsuNullableJson[String]
} derive(ToJson)

///|
async fn GetAnimeRelated::execute(
  self : GetAnimeRelated,
) -> Result[Json, @types.Error_] {
  @logging.log(
    @logging.Level::DEBUG,
    GRAPHQL_LOG_CONTEXT,
    "Executing AnimeRelated query.",
  )
  let query : String =
    #|query AnimeRelated($id: ID!, $first: Int!, $after: String) {
    #|  findAnimeById(id: $id) {
    #|    relationships(first: $first, after: $after) {
    #|      nodes {
    #|        kind
    #|        destination {
    #|          ... on Anime {
    #|            id
    #|            titles { canonical original romanized translated alternatives localized }
    #|            description(locales: ["en", "en_us", "en_jp", "ja_jp"])
    #|            posterImage { views(names: ["medium", "small"]) { name url } original { url } }
    #|            subtype
    #|          }
    #|        }
    #|      }
    #|      pageInfo { hasNextPage endCursor }
    #|    }
    #|  }
    #|}
  GraphQLRequest::new(query, self).send_cached("related", CACHE_TTL_SERIES_MS)
}

///|
priv struct GetAnimeEpisodes {
  id : String
  first : Int32
  after : KitsuNullableJson[String]
} derive(ToJson)

///|
async fn GetAnimeEpisodes::execute(
  self : GetAnimeEpisodes,
) -> Result[Json, @types.Error_] {
  @logging.log(
    @logging.Level::DEBUG,
    GRAPHQL_LOG_CONTEXT,
    "Executing AnimeEpisodes query.",
  )
  let query : String =
    #|query AnimeEpisodes($id: ID!, $first: Int!, $after: String) {
    #|  findAnimeById(id: $id) {
    #|    episodes(first: $first, after: $after, sort: [{on: NUMBER, direction: ASCENDING}]) {
    #|      nodes {
    #|        id
    #|        number
    #|        titles { translated romanized original }
    #|        description(locales: ["en", "en_us", "en_jp", "ja_jp"])
    #|        thumbnail { original { url } }
    #|      }
    #|      pageInfo { hasNextPage endCursor }
    #|    }
    #|  }
    #|}
  GraphQLRequest::new(query, self).send_cached(
    "episodes",
    CACHE_TTL_EPISODES_MS,
  )
}
