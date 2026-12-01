# The view tree the Storybook's parts draw (ui/src/view), written straight to HTML as its renderHtml
# writes it: attributes in the order given, nil and false dropped, true as a bare attribute. A part
# here must write what its model in ui/ writes, character for character (test/ui/goldens_test.rb).
module Markup
  VOID = %w[br hr img input meta link].freeze
  ESCAPES = { "&" => "&amp;", "<" => "&lt;", ">" => "&gt;", '"' => "&quot;" }.freeze

  module_function

  # An element: el("span", { class: "ob-tag" }, "CB"). Children are strings (escaped unless already
  # safe), numbers, elements, or arrays of them; nil and false are left out.
  def el(tag, attrs = {}, *children)
    open = "<#{tag}#{attributes(attrs)}>"
    return open.html_safe if VOID.include?(tag) # rubocop:disable Rails/OutputSafety

    "#{open}#{children.flatten.map { |child| child_html(child) }.join}</#{tag}>".html_safe # rubocop:disable Rails/OutputSafety
  end

  # Joins class names, skipping the empty ones.
  def cx(*names) = names.select(&:present?).join(" ")

  # Inline custom properties, for a value only the data knows (a depth bar's width).
  def vars(values) = values.map { |name, value| "--#{name}: #{value}" }.join("; ")

  def escape(text) = text.to_s.gsub(/[&<>"]/, ESCAPES)

  # A number as JavaScript's String(number) writes it: 64, not 64.0.
  def number(value)
    return value.to_s unless value.is_a?(Float)
    return value.to_i.to_s if value.finite? && value == value.truncate && value.abs < 1e21

    value.to_s
  end

  def attributes(attrs)
    attrs.filter_map do |name, value|
      next if value.nil? || value == false
      next " #{name}" if value == true

      %( #{name}="#{escape(value.is_a?(Numeric) ? number(value) : value)}")
    end.join
  end

  def child_html(child)
    case child
    when nil, false then ""
    when ActiveSupport::SafeBuffer then child
    when Numeric then number(child)
    else escape(child)
    end
  end
end
