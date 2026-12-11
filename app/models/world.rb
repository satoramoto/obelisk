# Auto-discovered mini UIs under worlds/<id>/index.html.
# Drop a folder with index.html (and optional <meta name="opal:tagline" content="...">) and it
# appears in /worlds and the [ / ] switcher with no registration file or build step.
World = Data.define(:id, :title, :tagline, :mood, :html_path) do
  const_set(:ROOT, Rails.root.join("worlds"))
  const_set(:IGNORED, %w[shared].freeze)
  const_set(:TITLE_RE, %r{<title>([^<]+)</title>}i)
  const_set(:TAGLINE_RE, /<meta\s+name=["']opal:tagline["']\s+content=["']([^"']+)["']/i)
  const_set(:MOOD_RE, /<meta\s+name=["']opal:mood["']\s+content=["']([^"']+)["']/i)
  const_set(:SHARED_MIME, {
    ".js" => "text/javascript; charset=utf-8",
    ".css" => "text/css; charset=utf-8",
    ".json" => "application/json; charset=utf-8",
    ".svg" => "image/svg+xml"
  }.freeze)

  def self.all(root: self::ROOT)
    return [] unless root.directory?

    world_dirs(root).filter_map { |dir| build_from_dir(dir) }.sort_by(&:id)
  end

  def self.find(id, root: self::ROOT)
    all(root: root).find { |world| world.id == id.to_s }
  end

  def self.launcher_path(root: self::ROOT)
    path = root.join("index.html")
    path.file? ? path : nil
  end

  def self.shared_asset(filename, root: self::ROOT)
    shared_dir = root.join("shared")
    return nil unless shared_dir.directory?

    match = shared_dir.children.find { |child| child.file? && child.basename.to_s == filename.to_s }
    return nil unless match

    mime = self::SHARED_MIME[match.extname]
    mime ? [ match, mime ] : nil
  end

  def self.world_dirs(root)
    root.children.select do |entry|
      entry.directory? && !entry.basename.to_s.start_with?(".") && !self::IGNORED.include?(entry.basename.to_s)
    end
  end
  private_class_method :world_dirs

  def self.build_from_dir(dir)
    html_path = dir.join("index.html")
    return nil unless html_path.file?

    id = dir.basename.to_s
    html = html_path.read(encoding: "UTF-8")
    new(
      id: id,
      title: extract_meta(html, self::TITLE_RE, id.capitalize),
      tagline: extract_meta(html, self::TAGLINE_RE, ""),
      mood: extract_meta(html, self::MOOD_RE, "calm"),
      html_path: html_path
    )
  end
  private_class_method :build_from_dir

  def self.extract_meta(html, pattern, fallback)
    html[pattern, 1]&.strip.presence || fallback
  end
  private_class_method :extract_meta

  def href = "/worlds/#{id}"

  def to_h
    { id: id, title: title, tagline: tagline, mood: mood, href: href }
  end
end
