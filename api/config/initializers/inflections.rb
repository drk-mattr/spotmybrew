# Rails pluraliza "cafe" como "caves" (regla de knife → knives).
ActiveSupport::Inflector.inflections(:en) do |inflect|
  inflect.irregular "cafe", "cafes"
end
