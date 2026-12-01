# A part or widget from the Storybook (ui/src/parts, ui/src/widgets) as Rails writes it: its props,
# with the model's defaults, and `html`, the markup its model draws. Props may come camelCased, as
# ui/goldens/props.json has them, or in snake_case.
class Part
  include Markup

  def self.props(*required, **defaults)
    @defaults = defaults
    (required + defaults.keys).each { |name| define_method(name) { @props[name] } }
  end

  def self.defaults = @defaults || {}
  def self.html(props = {}, *body) = new(props).html(*body)

  def self.normalize(props)
    case props
    when Hash then props.to_h { |key, value| [ snake(key), normalize(value) ] }
    when Array then props.map { |value| normalize(value) }
    else props
    end
  end

  # lastChange → :last_change; CB stays :CB.
  def self.snake(key) = key.to_s.gsub(/(?<=[a-z\d])([A-Z])/) { "_#{Regexp.last_match(1).downcase}" }.to_sym

  def initialize(props = {})
    @props = self.class.defaults.merge(Part.normalize(props))
  end

  attr_reader :props
end
