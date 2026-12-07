# Una story dentro de una destacada. Al borrar la story se va de sus destacadas (FK en cascada).
class HighlightItem < ApplicationRecord
  belongs_to :highlight
  belongs_to :story
end
