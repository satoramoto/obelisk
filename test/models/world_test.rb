require "test_helper"

class WorldTest < ActiveSupport::TestCase
  test "auto-discovers all six worlds with titles, taglines, and moods" do
    worlds = World.all
    assert_equal %w[airport lens receipt simcity stillness subway], worlds.map(&:id)
    assert_equal %w[airport simcity subway], worlds.select { |w| w.mood == "emergent" }.map(&:id)
    worlds.each do |world|
      assert_predicate world.title, :present?
      assert_predicate world.tagline, :present?
      assert_equal "/worlds/#{world.id}", world.href
    end
  end

  test "find returns only discovered worlds and blocks traversal" do
    assert_equal "simcity", World.find("simcity")&.id
    assert_nil World.find("shared")
    assert_nil World.find("../config/routes.rb")
    assert_nil World.find("nonexistent")
  end

  test "shared_asset returns only files inside worlds/shared" do
    path, mime = World.shared_asset("field.js")
    assert_equal "field.js", path.basename.to_s
    assert_equal "text/javascript; charset=utf-8", mime
    assert_nil World.shared_asset("../index.html")
    assert_nil World.shared_asset("missing.js")
  end
end
