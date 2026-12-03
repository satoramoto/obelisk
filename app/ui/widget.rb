# A widget: a Part drawn in a Panel, with the panel's props (its market, link group, size and the
# Desk's attributes, whether it fills the Desk and its open menu) taken from its own.
class Widget < Part
  FRAME = %i[symbol link width height expanded menu attrs].freeze

  private

  def panel(title, *body, **given)
    frame = { title: title, **props.slice(*FRAME) }
    Parts::Panel.html(frame.compact.merge(given), *body)
  end
end
