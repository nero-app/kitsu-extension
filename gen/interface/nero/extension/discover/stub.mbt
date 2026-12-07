///|
pub async fn get_sections(
  _background_group : @async-core.TaskGroup[Unit],
) -> Result[Array[Section], @types.Error_] {
  let trending = match @kitsu.get_trending_anime(6, None) {
    Ok(page) => page.series
    Err(error) => return Err(error)
  }
  let sections : Array[Section] = []
  let featured : Array[@types.Series] = []
  let mut spotlight : @types.Series? = None
  for i = 0; i < trending.length(); i = i + 1 {
    if i < 5 {
      featured.push(trending[i])
    } else if spotlight is None {
      spotlight = Some(trending[i])
    }
  }
  if !featured.is_empty() {
    sections.push(Section::Featured(featured))
  }
  if @session.is_authenticated() {
    sections.push(
      Section::Collection(Collection::{
        id: "watching",
        title: "Continue Watching",
      }),
    )
  }
  sections.push(
    Section::Collection(Collection::{ id: "trending", title: "Trending Now", }),
  )
  sections.push(
    Section::Collection(Collection::{ id: "airing", title: "Currently Airing", }),
  )
  if spotlight is Some(series) {
    sections.push(
      Section::Spotlight(Spotlight::{ series, media_resource: None, }),
    )
  }
  sections.push(
    Section::Collection(Collection::{ id: "upcoming", title: "Upcoming", }),
  )
  Ok(sections)
}

///|
pub async fn get_collection(
  collection_id : String,
  cursor : String?,
  background_group : @async-core.TaskGroup[Unit],
) -> Result[@types.SeriesPage, @types.Error_] {
  match collection_id {
    "watching" =>
      @tracker.list_entries(
        @tracker.WatchStatus::WATCHING,
        cursor,
        background_group,
      ).map(page => @types.SeriesPage::{
        series: page.entries.map(entry => entry.series),
        cursor: page.cursor,
      })
    "trending" => @kitsu.get_trending_anime(20, cursor)
    "airing" => @kitsu.get_anime_by_status("CURRENT", cursor)
    "upcoming" => @kitsu.get_anime_by_status("UPCOMING", cursor)
    _ => Err(@types.Error_::NotFound)
  }
}
