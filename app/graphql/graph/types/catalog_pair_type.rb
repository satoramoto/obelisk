module Graph
  module Types
    class CatalogPairType < BaseObject
      description "A pair the exchanges list, as the pair browser shows it (PairCatalog)."

      field :symbol, String, "The pair as the Desk spells it: BASE-QUOTE.", null: false
      field :name, String, "The base asset's name, as an exchange gives it, else its code.", null: false
      field :venues, [ String ], "The venues that list it: CB, KR, CDC.", null: false
      field :watched, Boolean, "Whether the feeds watch it.", null: false
    end
  end
end
