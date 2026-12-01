# Widget/Order Ticket: the reserved slot for order entry. v1 draws it disabled (dashed outline, the
# form at half opacity) so layouts keep room for it.
class Widgets::OrderTicket < Widget
  props :symbol, :base, :quote, :last, side: "buy", type: "Limit", link: "amber", width: 300, height: 420, decimals: 2

  def html
    panel("Order Ticket", form, reserved: true)
  end

  private

  def form
    el("form", { class: "ob-ticket", "aria-disabled": "true" },
       el("fieldset", { class: "ob-ticket__form", disabled: true }, sides,
          Parts::Tabs.html(tabs: %w[Limit Market Stop], active: type, label: "Order type"), fields,
          el("span", { class: "ob-spacer" })),
       el("button", { type: "submit", class: "ob-ticket__submit", disabled: true }, Icons.icon(:lock, 14),
          "Trading arrives in v2"))
  end

  def sides
    el("div", { class: "ob-ticket__side", role: "radiogroup", "aria-label": "Side" }, %w[buy sell].map do |option|
      el("button", { type: "button", class: "ob-ticket__side-option", "data-side": option, role: "radio",
                     "aria-checked": (option == side).to_s }, option.capitalize)
    end)
  end

  def fields
    [ field("Price", Format.price(last, decimals), quote), field("Amount", Format.price(0, 4), base),
      field("Total", Format.price(0, 2), quote) ]
  end

  def field(label, value, unit)
    el("label", { class: "ob-field" }, el("span", { class: "ob-field__label" }, label),
       el("span", { class: "ob-field__box" },
          el("input", { class: "ob-field__input ob-num", value: value, disabled: true, "aria-label": label }),
          el("span", { class: "ob-field__unit" }, unit)))
  end
end
