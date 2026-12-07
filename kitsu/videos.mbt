///|
type VideoResolver = async (String, String) -> Result[
  Array[@types.Video],
  @types.Error_,
]

///|
let video_resolver : Ref[VideoResolver] = { val: async fn(_, _) { Ok([]) }, }

///|
pub async fn get_series_videos(
  series_id : String,
  episode_id : String,
) -> Result[Array[@types.Video], @types.Error_] {
  (video_resolver.val)(series_id, episode_id)
}
