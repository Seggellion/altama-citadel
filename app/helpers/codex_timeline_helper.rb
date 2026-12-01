# View helpers for the Encarta-style Codex timeline (app/views/codex/timeline/*).
module CodexTimelineHelper
  # Shown before year numbers ("AD 1975" style). Blank until the owner picks one (e.g. "SC").
  YEAR_PREFIX = "".freeze

  # Year label as plain text: "2956", or "SC 2956" once YEAR_PREFIX is set.
  def codex_year_label(year)
    [YEAR_PREFIX.presence, year].compact.join(" ")
  end

  # Year label with the prefix in a <small>, for the large watermark numbers.
  def codex_year_watermark(year)
    return year.to_s if YEAR_PREFIX.blank?

    safe_join([content_tag(:small, YEAR_PREFIX), year.to_s], " ")
  end

  # URL of an entry's icon: the attached file, else icon_path from the asset pipeline, else nil
  # (the view then draws the default era-coloured icon).
  def codex_timeline_icon_url(entry)
    return rails_blob_path(entry.icon, only_path: true) if entry.icon.attached?
    return nil if entry.icon_path.blank?

    asset_path(entry.icon_path)
  rescue StandardError
    nil
  end
end
