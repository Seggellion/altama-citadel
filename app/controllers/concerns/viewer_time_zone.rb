# The viewer's time zone, from the `tz` cookie the layout sets from the browser
# (Intl.DateTimeFormat().resolvedOptions().timeZone). Falls back to the org zone, Pacific
# (Codex::EventTime.org_zone, America/Vancouver), when the cookie is missing or not a valid IANA zone.
#
# This deliberately does not change Time.zone for the request: other features (Extra Life,
# giveaways, trade sessions) compute dates in their own zones. Event code asks for
# viewer_time_zone explicitly when it parses form input or formats times.
module ViewerTimeZone
  extend ActiveSupport::Concern

  COOKIE = "tz".freeze

  included do
    helper_method :viewer_time_zone, :viewer_time_zone_known? if respond_to?(:helper_method)
  end

  def viewer_time_zone
    @viewer_time_zone ||= Codex::EventTime.zone_for(cookies[COOKIE]) || Codex::EventTime.org_zone
  end

  # True when the zone came from the viewer's browser rather than the org fallback.
  def viewer_time_zone_known?
    Codex::EventTime.zone_for(cookies[COOKIE]).present?
  end
end
