# Image renaming script following Rails' parameterize logic
# Usage: ruby rename_images.rb <image_folder>
# Example: ruby rename_images.rb ./images

require 'fileutils'

def parameterize(str)
  str
    .unicode_normalize(:nfd)          # decompose accented characters
    .gsub(/[^\x00-\x7F]/, '')         # remove non-ASCII characters (detached accents)
    .downcase
    .gsub(/[^a-z0-9\s\-_]/, '')       # keep letters, digits, spaces, dashes, underscores 
    .gsub(/[\s_]+/, '-')              # spaces and underscores → dashes
    .gsub(/-+/, '-')                  # multiple dashes → single dash
    .gsub(/^-|-$/, '')                # remove leading/trailing dashes
end

folder = ARGV[0] || '.'

unless Dir.exist?(folder)
  puts "❌ Folder not found: #{folder}"
  exit 1
end

extensions = %w[.jpg .jpeg .png .webp .gif .avif]

files = Dir.entries(folder)
  .select { |f| extensions.include?(File.extname(f).downcase) }
  .sort

if files.empty?
  puts "No images found in: #{folder}"
  exit 0
end

puts "📁 Folder: #{File.expand_path(folder)}"
puts "🖼️  #{files.size} image(s) found\n\n"

renamed = 0
skipped = 0

files.each do |filename|
  ext       = File.extname(filename).downcase
  basename  = File.basename(filename, ext)
  new_name  = "#{parameterize(basename)}#{ext}"
  old_path  = File.join(folder, filename)
  new_path  = File.join(folder, new_name)

  if filename == new_name
    puts "  ✅ unchanged   #{filename}"
    skipped += 1
    next
  end
  
  if File.exist?(new_path)
    puts "  ⚠️  conflict   #{filename} → #{new_name} (file already exists, skipped)"
    skipped += 1
    next
  end

  FileUtils.mv(old_path, new_path)
  puts "  🔄 renamed   #{filename}" 
  puts "          →  #{new_name}"
  renamed += 1
end

puts "\n✔️  #{renamed} renamed, #{skipped} skipped"
