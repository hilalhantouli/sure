# Registry of madhhab rule sets. The calculator only talks to the object this
# returns, so another madhhab is added as a new class here and nothing else.
module Zakat::Madhhab
  REGISTRY = {
    "shafii" => "Zakat::Madhhab::Shafii",
    "hanbali" => "Zakat::Madhhab::Hanbali"
  }.freeze

  class UnknownMadhhabError < ArgumentError; end

  def self.for(name)
    class_name = REGISTRY[name.to_s]
    raise UnknownMadhhabError, "Unknown madhhab: #{name.inspect}" unless class_name

    class_name.constantize.new
  end
end
