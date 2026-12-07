///|
pub async fn filters(
  _background_group : @async-core.TaskGroup[Unit],
) -> Result[Array[@types.FilterCategory], @types.Error_] {
  @kitsu.filters()
}

///|
pub async fn search(
  query : String,
  cursor : String?,
  filters : Array[@types.SearchFilter],
  _background_group : @async-core.TaskGroup[Unit],
) -> Result[@types.SeriesPage, @types.Error_] {
  @kitsu.search(query, cursor, filters)
}

///|
pub async fn get_series_info(
  series_id : String,
  _background_group : @async-core.TaskGroup[Unit],
) -> Result[@types.Series, @types.Error_] {
  @kitsu.get_series_info(series_id)
}

///|
pub async fn get_related_series(
  series_id : String,
  cursor : String?,
  _background_group : @async-core.TaskGroup[Unit],
) -> Result[@types.RelatedSeriesPage, @types.Error_] {
  @kitsu.get_related_series(series_id, cursor)
}

///|
pub async fn get_series_episodes(
  series_id : String,
  cursor : String?,
  _background_group : @async-core.TaskGroup[Unit],
) -> Result[@types.EpisodesPage, @types.Error_] {
  @kitsu.get_series_episodes(series_id, cursor)
}

///|
pub async fn get_series_videos(
  series_id : String,
  episode_id : String,
  _background_group : @async-core.TaskGroup[Unit],
) -> Result[Array[@types.Video], @types.Error_] {
  @kitsu.get_series_videos(series_id, episode_id)
}
