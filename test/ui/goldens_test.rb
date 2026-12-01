require "test_helper"

# Holds the parts and widgets as Rails writes them (app/ui) to what the Storybook draws: every case in
# ui/goldens/parts.json, written by ui's goldens test from its models, is drawn here with the same props
# (ui/goldens/props.json) and must match character for character. When a part changes in ui/, run
# `npm run goldens` there, then change its twin here.
class GoldensTest < ActiveSupport::TestCase
  GOLDENS = Rails.root.join("ui/goldens")
  PARTS = JSON.parse(GOLDENS.join("parts.json").read)
  PROPS = JSON.parse(GOLDENS.join("props.json").read)

  test "every golden has a part" do
    assert_equal PARTS.keys.sort, PROPS.keys.sort
    PARTS.each_key { |name| assert part(name), "No part draws #{name}" }
  end

  PARTS.each do |name, html|
    test name do
      assert_equal html, part(name).html(PROPS.fetch(name)).to_s
    end
  end

  private

  def part(name)
    part = name.split(":").first.underscore.camelize
    "Parts::#{part}".safe_constantize || "Widgets::#{part}".safe_constantize
  end
end
