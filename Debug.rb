#!/usr/bin/env ruby

require 'tty-prompt'
require 'json'
require 'fileutils'

class DebugTool
  def initialize
    @prompt = TTY::Prompt.new
    @current_app = nil
    @params_file = 'debug_params.json'
    @params = load_params
  end

  def run
    loop do
      system("clear")
      display_banner
      choice = main_menu
      case choice
      when 'params'
        params_menu
      when 'current_app'
        current_app_menu
      when 'trace'
        trace_menu
      when 'exit'
        puts "Goodbye!"
        break
      end
    end
  end

  private

  def display_banner
    puts <<~BANNER
      
      ╔══════════════════════════════════════╗
      ║                                      ║
      ║               DEBUG                  ║
      ║                                      ║
      ╚══════════════════════════════════════╝
      
    BANNER
  end

  def main_menu
    @prompt.select("Choose an option:", {
      'Params' => 'params',
      'Current App' => 'current_app',
      'Trace' => 'trace',
      'Exit' => 'exit'
    })
  end

  def params_menu
    loop do
      system("clear")

      current_app_info = @current_app ? " (#{@current_app})" : " (No app selected)"
      choice = @prompt.select("Params CRUD#{current_app_info}:", {
        'List Parameters' => 'list',
        'Add Parameter' => 'add',
        'Edit Parameter' => 'edit',
        'Delete Parameter' => 'delete',
        'Back to Main Menu' => 'back'
      })

      case choice
      when 'list'
        list_params
      when 'add'
        add_param
      when 'edit'
        edit_param
      when 'delete'
        delete_param
      when 'back'
        break
      end
    end
  end

  def current_app_menu
    rails_apps = find_rails_apps
    
    if rails_apps.empty?
      puts "No Rails applications found in the current directory."
      @prompt.keypress("Press any key to continue...")
      return
    end

    choices = rails_apps.map { |app| [app, app] }.to_h
    choices['None (clear selection)'] = 'none'
    choices['Back to Main Menu'] = 'back'

    choice = @prompt.select("Select Rails application:", choices)
    
    case choice
    when 'back'
      return
    when 'none'
      @current_app = nil
      puts "Current app cleared."
    else
      @current_app = choice
      puts "Current app set to: #{@current_app}"
    end
    
    @prompt.keypress("Press any key to continue...")
  end

  def trace_menu
    if @current_app.nil?
      puts "No Rails application selected. Please select an app first."
      @prompt.keypress("Press any key to continue...")
      return
    end

    puts "Trace functionality for: #{@current_app}"
    puts "This would implement debugging/tracing features for the Rails app."
    # TODO: Implement actual tracing functionality
    @prompt.keypress("Press any key to continue...")
  end

  def find_rails_apps
    Dir.glob('*/').select do |dir|
      File.exist?(File.join(dir, 'config.ru')) || 
      File.exist?(File.join(dir, 'config', 'application.rb'))
    end.map { |dir| dir.chomp('/') }
  end

  def load_params
    return {} unless File.exist?(@params_file)
    
    begin
      JSON.parse(File.read(@params_file))
    rescue JSON::ParserError
      {}
    end
  end

  def save_params
    File.write(@params_file, JSON.pretty_generate(@params))
  end

  def get_app_params
    return {} if @current_app.nil?
    @params[@current_app] ||= {}
  end

  def multi_line_input(default_text = nil)
    lines = []
    
    # If default text is provided, split it into lines and display it
    if default_text
      default_lines = default_text.split("\n")
      default_lines.each_with_index do |line, index|
        puts "#{index + 1}: #{line}"
      end
      puts "\nYou can edit above content. Start typing to replace, or press ENTER to keep current content:"
      lines = default_lines.dup
    end
    
    consecutive_enters = 0
    line_number = lines.length + 1
    
    loop do
      print "#{line_number}: "
      input = gets.chomp
      
      if input.empty?
        consecutive_enters += 1
        if consecutive_enters >= 2
          break
        end
        lines << input
        line_number += 1
      else
        consecutive_enters = 0
        # If this is the first input and we had default text, clear it
        if default_text && line_number == (default_lines&.length || 0) + 1
          lines.clear
          line_number = 1
        end
        lines << input
        line_number += 1
      end
    end
    
    # Remove the last empty line(s) that were used to signal completion
    while lines.last&.empty?
      lines.pop
    end
    
    lines.join("\n")
  end

  def list_params
    app_params = get_app_params
    
    if @current_app.nil?
      puts "No Rails application selected."
    elsif app_params.empty?
      puts "No parameters found for #{@current_app}."
    else
      puts "\nParameters for #{@current_app}:"
      puts "=" * 40
      app_params.each do |key, value|
        puts "#{key}: #{value}"
      end
    end
    
    @prompt.keypress("Press any key to continue...")
  end

# Example JSON format:
# {
#   "post": {
#     "title": "Sample Blog Post",
#     "body": "This is a sample body for the blog post. It contains some dummy content.",
#     "published_at": "2023-10-05T14:30:00Z",
#     "category_id": 2,
#     "tag_ids": [1, 3, 5]
#   }
# }

  def add_param
    if @current_app.nil?
      puts "No Rails application selected. Please select an app first."
      @prompt.keypress("Press any key to continue...")
      return
    end

    params_name = @prompt.ask("Enter parameter name:")
    return if params_name.nil? || params_name.strip.empty?
    
    puts "\nEnter parameter value (JSON format):"
    puts "Remember: JSON keys must be quoted with double quotes!"
    puts "Example: {\"key\": \"value\"} not {key: \"value\"}"
    puts "Press double ENTER (empty line) to finish editing"
    puts "-" * 50
    
    value = multi_line_input
    return if value.nil? || value.strip.empty?
    
    begin
      parsed_value = JSON.parse(value)
    rescue JSON::ParserError => e
      puts "Invalid JSON format: #{e.message}"
      puts "\nCommon JSON syntax rules:"
      puts "- Keys must be quoted with double quotes: \"key\""
      puts "- Use colons after keys: \"key\": \"value\""
      puts "- Strings must be quoted with double quotes"
      puts "- No trailing commas allowed"
      puts "\nCorrect: {\"post\": {\"title\": \"Sample\"}}"
      puts "Wrong:   {post: {title: \"Sample\"}}"
      @prompt.keypress("Press any key to continue...")
      return
    end

    @params[@current_app] ||= {}
    @params[@current_app][params_name.strip] = parsed_value
    save_params
    
    puts "Parameter '#{params_name}' added successfully!"
    @prompt.keypress("Press any key to continue...")
  end

  def edit_param
    if @current_app.nil?
      puts "No Rails application selected."
      @prompt.keypress("Press any key to continue...")
      return
    end

    app_params = get_app_params
    if app_params.empty?
      puts "No parameters found for #{@current_app}."
      @prompt.keypress("Press any key to continue...")
      return
    end

    choices = app_params.keys.map { |key| [key, key] }.to_h
    choices['Cancel'] = 'cancel'
    
    key = @prompt.select("Select parameter to edit:", choices)
    return if key == 'cancel'

    current_value = app_params[key]
    puts "\nCurrent value:"
    puts JSON.pretty_generate(current_value)
    puts "\nEnter new value (JSON format):"
    puts "Remember: JSON keys must be quoted with double quotes!"
    puts "Example: {\"key\": \"value\"} not {key: \"value\"}"
    puts "Press double ENTER (empty line) to finish editing"
    puts "-" * 50
    
    # Pre-populate with current value formatted nicely
    default_json = JSON.pretty_generate(current_value)
    new_value = multi_line_input(default_json)
    return if new_value.nil? || new_value.strip.empty?

    begin
      parsed_value = JSON.parse(new_value)
    rescue JSON::ParserError => e
      puts "Invalid JSON format: #{e.message}"
      puts "\nCommon JSON syntax rules:"
      puts "- Keys must be quoted with double quotes: \"key\""
      puts "- Use colons after keys: \"key\": \"value\""
      puts "- Strings must be quoted with double quotes"
      puts "- No trailing commas allowed"
      puts "\nCorrect: {\"post\": {\"title\": \"Sample\"}}"
      puts "Wrong:   {post: {title: \"Sample\"}}"
      @prompt.keypress("Press any key to continue...")
      return
    end

    @params[@current_app][key] = parsed_value
    save_params
    
    puts "Parameter '#{key}' updated successfully!"
    @prompt.keypress("Press any key to continue...")
  end

  def delete_param
    if @current_app.nil?
      puts "No Rails application selected."
      @prompt.keypress("Press any key to continue...")
      return
    end

    app_params = get_app_params
    if app_params.empty?
      puts "No parameters found for #{@current_app}."
      @prompt.keypress("Press any key to continue...")
      return
    end

    choices = app_params.keys.map { |key| [key, key] }.to_h
    choices['Cancel'] = 'cancel'
    
    key = @prompt.select("Select parameter to delete:", choices)
    return if key == 'cancel'

    if @prompt.yes?("Are you sure you want to delete '#{key}'?")
      @params[@current_app].delete(key)
      save_params
      puts "Parameter '#{key}' deleted successfully!"
    end
    
    @prompt.keypress("Press any key to continue...")
  end
end

# Run the program
if __FILE__ == $0
  debug_tool = DebugTool.new
  debug_tool.run
end
