require "csv"

class CsvImportService
  def self.call(file)
    new(file).call
  end

  def initialize(file)
    @file = file
  end

  def call
    imported = 0
    errors = []

    CSV.foreach(@file.path, headers: true, col_sep: detect_separator) do |row|
      name = row["name"]&.strip
      selling_price = row["selling_price"]&.strip&.gsub(",", ".")&.to_f

      if name.blank? || selling_price.to_f <= 0
        errors << "Invalid row : #{row.to_h}"
        next
      end

      card = Card.find_by("name ILIKE ?", name)
      unless card
        errors << "Card not found : #{name}"
        next
      end

      user_card = UserCard.find_or_initialize_by(card: card)
      user_card.selling_price = selling_price
      user_card.quantity = row["quantity"]&.to_i&.positive? ? row["quantity"].to_i : 1

      if user_card.save
        imported += 1
      else
        errors << "Error #{name} : #{user_card.errors.full_messages.join(', ')}"
      end
    end

    { imported: imported, errors: errors }
  end

  private

  def detect_separator
    first_line = File.open(@file.path, &:readline)
    first_line.include?(";") ? ";" : ","
  end
end
