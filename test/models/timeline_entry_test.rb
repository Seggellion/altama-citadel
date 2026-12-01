require "test_helper"

class TimelineEntryTest < ActiveSupport::TestCase
  self.fixture_table_names = []

  def entry(title, year, **attrs)
    TimelineEntry.create!({ title: title, year: year }.merge(attrs))
  end

  test "visible returns published entries in chronological order" do
    dated = entry("Dated", 2546, month: 3, day: 14)
    major = entry("Major", 2546, importance: 3)
    minor = entry("Minor", 2546, importance: 0)
    early = entry("Early", 2271)
    month_only = entry("Month only", 2546, month: 3)
    entry("Hidden", 2300, published: false)

    assert_equal [early, major, minor, month_only, dated].map(&:title), TimelineEntry.visible.map(&:title)
  end

  test "visible limits to an SC year range" do
    entry("A", 2271)
    entry("B", 2546)
    entry("C", 2792)
    entry("D", 2945)

    assert_equal %w[B C], TimelineEntry.visible(from: 2500, to: 2800).map(&:title)
    assert_equal %w[C D], TimelineEntry.visible(from: 2792).map(&:title)
    assert_equal %w[A], TimelineEntry.visible(to: 2271).map(&:title)
  end

  test "validations" do
    assert_not TimelineEntry.new(title: "No year").valid?
    assert_not TimelineEntry.new(year: 2546).valid?
    assert_not TimelineEntry.new(title: "Bad month", year: 2546, month: 13).valid?
    assert_not TimelineEntry.new(title: "Bad day", year: 2546, month: 1, day: 32).valid?
    assert_not TimelineEntry.new(title: "Day without month", year: 2546, day: 3).valid?
    assert TimelineEntry.new(title: "Ok", year: 2546, month: 12, day: 31).valid?

    entry("Taken", 2546, slug: "taken")
    assert_not TimelineEntry.new(title: "Dupe", year: 2600, slug: "taken").valid?
  end

  test "slug defaults from year and title" do
    assert_equal "2546-ivar-messer-becomes-imperator", entry("Ivar Messer becomes Imperator", 2546).slug
  end

  test "sc_date_label" do
    assert_equal "2546", TimelineEntry.new(year: 2546).sc_date_label
    assert_equal "Mar 2546", TimelineEntry.new(year: 2546, month: 3).sc_date_label
    assert_equal "Mar 14, 2546", TimelineEntry.new(year: 2546, month: 3, day: 14).sc_date_label
  end

  test "eras: overlapping, ongoing and end year validation" do
    upe = TimelineEra.create!(name: "UPE", start_year: 2380, end_year: 2523)
    messer = TimelineEra.create!(name: "Messer", start_year: 2546, end_year: 2792)
    modern = TimelineEra.create!(name: "Modern", start_year: 2792)
    tevarin = TimelineEra.create!(name: "Tevarin", start_year: 2541, end_year: 2610, lane: 1)

    assert modern.ongoing?
    assert_not messer.ongoing?
    assert_equal "messer", messer.slug

    assert_equal [messer, tevarin], TimelineEra.overlapping(2550, 2600).to_a
    assert_equal [modern], TimelineEra.overlapping(2900, 2956).to_a
    assert_equal [upe, messer, modern, tevarin], TimelineEra.overlapping(nil, nil).to_a

    assert_not TimelineEra.new(name: "Backwards", start_year: 2600, end_year: 2500).valid?
  end
end
