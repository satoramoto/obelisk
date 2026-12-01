# A widget: a Part drawn in a Panel, with the panel's props (its market, link group, size and the
# Desk's attributes) taken from its own.
class Widget < Part
  private

  def panel(title, *body, **given)
    frame = { title: title, symbol: props[:symbol], link: props[:link], width: props[:width], height: props[:height],
              attrs: props[:attrs] }
    Parts::Panel.html(frame.compact.merge(given), *body)
  end
end
