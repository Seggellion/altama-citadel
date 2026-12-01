# A themed band on the Codex timeline (e.g. "Messer Era", 2546-2792). Years are SC years.
# Eras on different lanes may overlap; end_year nil means the era is still ongoing.
class TimelineEra < ApplicationRecord
  has_many :timeline_entries, dependent: :nullify

  before_validation :default_slug

  validates :name, presence: true
  validates :start_year, presence: true, numericality: { only_integer: true }
  validates :end_year, numericality: { only_integer: true, greater_than_or_equal_to: :start_year },
                       allow_nil: true, if: :start_year
  validates :lane, :position, numericality: { only_integer: true }
  validates :slug, presence: true, uniqueness: true

  # Eras that overlap the SC year range from..to (either bound may be nil for open-ended).
  scope :overlapping, lambda { |from, to|
    rel = all
    rel = rel.where("timeline_eras.start_year <= ?", to) if to
    rel = rel.where("timeline_eras.end_year IS NULL OR timeline_eras.end_year >= ?", from) if from
    rel.order(:lane, :start_year, :position)
  }

  def ongoing?
    end_year.nil?
  end

  private

  def default_slug
    self.slug = name.to_s.parameterize if slug.blank? && name.present?
  end
end
