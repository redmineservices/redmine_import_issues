require 'roo'
require 'roo-xls'

module ImportIssuesEngine
  SOURCES = %w[ignore file redmine]

  class Book
    EXTENSIONS = %w[.xls .xlsx .ods].freeze

    attr_accessor :file

    def load_file(filename)
      extension = File.extname(filename.to_s).downcase
      raise ErrorLoadingFile, 'Unsupported spreadsheet format' unless EXTENSIONS.include?(extension)

      self.file = case extension
                  when '.xls' then Roo::Excel.new(filename)
                  when '.xlsx' then Roo::Excelx.new(filename)
                  when '.ods' then Roo::OpenOffice.new(filename)
                  end
      true
    rescue StandardError => e
      self.file = nil
      raise ErrorLoadingFile, e.message
    end

    def headers
      h = []
      1.upto(file.last_column) do |header|
        h << [file.cell(1, header), header]
      end
      h
    end

    def self.check_file(filename)
      EXTENSIONS.include?(File.extname(filename.to_s).downcase)
    end

    delegate :first_column, to: :file

    delegate :first_row, to: :file

    def first_data_row
      file.first_row + 1
    end

    delegate :last_column, to: :file

    delegate :last_row, to: :file

    def load_row(row_line)
      row = {}
      file.first_column.upto(file.last_column) do |column|
        row[column] = {
          value: file.cell(row_line, column),
          format: file.celltype(row_line, column)
        }
      end
      row
    end

  end

  class ErrorLoadingFile < StandardError; end
end
