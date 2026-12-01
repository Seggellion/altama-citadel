# An icon + caption event on the Codex timeline, placed by SC year (month and day optional).
class TimelineEntry < ApplicationRecord
  belongs_to :timeline_era, optional: true
  belongs_to :article, optional: true
  has_one_attached :icon

  before_validation :default_slug

  validates :title, presence: true
  validates :year, presence: true, numericality: { only_integer: true }
  validates :month, numericality: { only_integer: true, in: 1..12 }, allow_nil: true
  validates :day, numericality: { only_integer: true, in: 1..31 }, allow_nil: true
  validates :importance, numericality: { only_integer: true }
  validates :published, inclusion: { in: [true, false] }
  validates :slug, presence: true, uniqueness: true
  validate :day_requires_month

  # Published entries in chronological order (year-only entries before dated ones in the same
  # year, then more important first), optionally limited to the SC year range from..to.
  scope :visible, lambda { |from: nil, to: nil|
    rel = where(published: true)
    rel = rel.where("timeline_entries.year >= ?", from) if from
    rel = rel.where("timeline_entries.year <= ?", to) if to
    # COALESCE(month/day, 0) sorts year-only entries first and, unlike NULLS FIRST SQL, keeps the
    # relation reversible (.last / reverse_order).
    rel.order(:year)
       .order(zero_if_null(:month).asc, zero_if_null(:day).asc)
       .order(importance: :desc, id: :asc)
  }

  def self.zero_if_null(column)
    Arel::Nodes::NamedFunction.new("COALESCE", [arel_table[column], Arel::Nodes.build_quoted(0)])
  end

  # "2546", "Mar 2546" or "Mar 14, 2546".
  def sc_date_label
    return year.to_s if month.nil?

    month_name = Date::ABBR_MONTHNAMES[month]
    day ? "#{month_name} #{day}, #{year}" : "#{month_name} #{year}"
  end

  private

  def default_slug
    self.slug = "#{year}-#{title.to_s.parameterize}" if slug.blank? && title.present? && year.present?
  end

  def day_requires_month
    errors.add(:day, "requires a month") if day.present? && month.blank?
  end
end
