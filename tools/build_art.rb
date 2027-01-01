#!/usr/bin/env ruby
# frozen_string_literal: true

# Builds the starter art for Raccoon Fighters: Minecraft Bedrock-style ".geo.json"
# models plus painted PNG textures. No gems needed.
#
#   ruby tools/build_art.rb              # rebuild everything
#   ruby tools/build_art.rb paws         # only models whose id matches
#
# Every model this writes can be opened in Blockbench ("Bedrock Entity"). Once
# you've hand-edited one there, delete its definition below (or just don't
# rebuild it) so your edits don't get overwritten.
#
# Coordinates are Bedrock model units (16 = 1 meter, 1 block). Models face -Z
# (north). +X in Bedrock is the model's LEFT side, same as Minecraft.
#
# Each cube gets a block of texture laid out Minecraft "box UV" style. Paint
# details with `decals:`: one string per pixel row, as you look at that face
# from outside. Characters are looked up in the palette; "." leaves the base
# colour and "_" makes the pixel transparent.

require "json"
require "zlib"
require "fileutils"

ROOT = File.expand_path("..", __dir__)

module PNG
  def self.write(path, width, height, pixels)
    raw = String.new(encoding: Encoding::BINARY)
    height.times do |y|
      raw << "\x00".b
      width.times { |x| raw << pixels[(y * width) + x].pack("C4") }
    end
    png = "\x89PNG\r\n\x1a\n".b
    png << chunk("IHDR", [width, height, 8, 6, 0, 0, 0].pack("NNCCCCC"))
    png << chunk("IDAT", Zlib::Deflate.deflate(raw, Zlib::BEST_COMPRESSION))
    png << chunk("IEND", "".b)
    File.binwrite(path, png)
  end

  def self.chunk(type, data)
    body = type.b + data.b
    [data.bytesize].pack("N") + body + [Zlib.crc32(body)].pack("N")
  end
end

class Model
  BASE_PALETTE = {
    "k" => "#161212", "w" => "#ffffff", "r" => "#d83a3a", "b" => "#3a6fd8",
    "y" => "#f5c542", "g" => "#4caf50", "p" => "#f2a7b0", "o" => "#f0a030",
  }.freeze
  FACE_LIGHT = { "up" => 1.12, "down" => 0.72, "north" => 1.0, "south" => 0.94,
                 "east" => 0.88, "west" => 0.88 }.freeze

  Bone = Struct.new(:name, :pivot, :parent, :rotation, :cubes)
  Cube = Struct.new(:origin, :size, :color, :faces, :decals, :rotation, :pivot, :uv)

  attr_reader :id

  def initialize(id, path, palette = {})
    @id = id
    @path = path
    @palette = BASE_PALETTE.merge(palette)
    @bones = []
  end

  def bone(name, pivot, parent: nil, rotation: nil)
    @current = Bone.new(name, pivot, parent, rotation, [])
    @bones << @current
    yield if block_given?
  end

  # color: base colour. faces: per-face base colour overrides.
  def cube(origin, size, color, faces: {}, decals: {}, rotation: nil, pivot: nil)
    raise "#{@id}: cube sizes must be whole numbers" unless size.all? { |s| s.is_a?(Integer) && s.positive? }

    @current.cubes << Cube.new(origin, size, color, faces, decals, rotation, pivot, nil)
  end

  def build!
    tex_w, tex_h = pack_uvs
    FileUtils.mkdir_p(File.join(ROOT, @path))
    PNG.write(File.join(ROOT, @path, "texture.png"), tex_w, tex_h, paint(tex_w, tex_h))
    File.write(File.join(ROOT, @path, "model.geo.json"), JSON.pretty_generate(geometry(tex_w, tex_h)) + "\n")
    puts format("  %-28s %dx%d texture, %d bones", @path, tex_w, tex_h, @bones.size)
  end

  private

  def cubes
    @bones.flat_map(&:cubes)
  end

  # Shelf-pack each cube's box-UV block into the smallest square texture.
  def pack_uvs
    blocks = cubes.map { |c| w, h, d = c.size; [c, (2 * d) + (2 * w), d + h] }
    blocks.sort_by! { |_, bw, bh| [-bh, -bw] }
    [16, 32, 64, 128, 256].each do |size|
      next if blocks.any? { |_, bw, _| bw > size }

      x = y = row = 0
      placed = blocks.map do |c, bw, bh|
        if x + bw > size
          x = 0
          y += row
          row = 0
        end
        spot = [c, x, y]
        x += bw
        row = [row, bh].max
        spot
      end
      next if y + row > size

      placed.each { |c, px, py| c.uv = [px, py] }
      return [size, size]
    end
    raise "#{@id}: too much texture to fit in 256x256"
  end

  def face_rects(cube)
    u, v = cube.uv
    w, h, d = cube.size
    {
      "east" => [u, v + d, d, h], "north" => [u + d, v + d, w, h],
      "west" => [u + d + w, v + d, d, h], "south" => [u + (2 * d) + w, v + d, w, h],
      "up" => [u + d, v, w, d], "down" => [u + d + w, v, w, d],
    }
  end

  def paint(tex_w, tex_h)
    pixels = Array.new(tex_w * tex_h) { [0, 0, 0, 0] }
    rng = Random.new(@id.sum)
    cubes.each do |cube|
      face_rects(cube).each do |face, (fx, fy, fw, fh)|
        light = FACE_LIGHT.fetch(face)
        base = rgba(cube.faces.fetch(face.to_sym, cube.color))
        fh.times do |y|
          fw.times do |x|
            pixels[((fy + y) * tex_w) + fx + x] = shade(base, light * (1 + ((rng.rand - 0.5) * 0.1)))
          end
        end
        Array(cube.decals[face.to_sym]).each_with_index do |row, y|
          row.each_char.with_index do |ch, x|
            next if ch == "." || x >= fw || y >= fh

            color = ch == "_" ? [0, 0, 0, 0] : shade(rgba(@palette.fetch(ch)), light)
            pixels[((fy + y) * tex_w) + fx + x] = color
          end
        end
      end
    end
    pixels
  end

  def geometry(tex_w, tex_h)
    {
      "format_version" => "1.12.0",
      "minecraft:geometry" => [{
        "description" => {
          "identifier" => "geometry.#{@id}", "texture_width" => tex_w, "texture_height" => tex_h,
          "visible_bounds_width" => 3, "visible_bounds_height" => 3, "visible_bounds_offset" => [0, 1, 0],
        },
        "bones" => @bones.map do |b|
          bone = { "name" => b.name, "pivot" => b.pivot }
          bone["parent"] = b.parent if b.parent
          bone["rotation"] = b.rotation if b.rotation
          bone["cubes"] = b.cubes.map do |c|
            cube = { "origin" => c.origin, "size" => c.size, "uv" => c.uv }
            cube["rotation"] = c.rotation if c.rotation
            cube["pivot"] = c.pivot if c.pivot
            cube
          end
          bone.delete("cubes") if bone["cubes"].empty?
          bone
        end,
      }],
    }
  end

  def rgba(hex)
    h = hex.delete("#")
    [h[0, 2], h[2, 2], h[4, 2], h.length >= 8 ? h[6, 2] : "ff"].map { |x| x.to_i(16) }
  end

  def shade(color, factor)
    color[0, 3].map { |c| (c * factor).round.clamp(0, 255) } + [color[3]]
  end
end

MODELS = []
def model(id, path, palette = {}, &block)
  m = Model.new(id, path, palette)
  m.instance_eval(&block)
  MODELS << m
end

# Scruffy fur: rows of base colour with random darker (d) and lighter (l) hairs.
def fur_rows(width, height, seed)
  rng = Random.new(seed)
  Array.new(height) { Array.new(width) { rng.rand < 0.16 ? "d" : (rng.rand < 0.16 ? "l" : ".") }.join }
end

FUR = "#8b857f"
SKIN = "#574d52"

# --- Raccoon hands ----------------------------------------------------------------
# What you see when you play as the raccoon. They point forward (-Z) and lie flat; scripts/hands.gd
# poses them. Bone names matter: <side>Paw > <side>Hand > <side>Finger0..3 > <side>Tip0..3,
# plus <side>Thumb. Keep those and you can redraw the rest however you like.

model "raccoon_hands", "fighters/raccoon/hands", "d" => "#67615d", "l" => "#aaa49c", "s" => "#7a6c72", "c" => "#e9dfc8" do
  { "right" => -1, "left" => 1 }.each do |side, dir|
    # x: distance from the paw's middle toward the thumb side, w: cube width.
    mid = 16 * dir
    at = ->(x, w) { dir == 1 ? mid - x - w : mid + x }

    bone "#{side}Paw", [mid, 0, 26] do
      cube [at.(-6, 12), -5, 6], [12, 10, 40], FUR,
           decals: { up: fur_rows(12, 40, 1), east: fur_rows(40, 10, 2), west: fur_rows(40, 10, 3) }
      # shaggy cuff
      cube [at.(-5, 10), -4, 3], [10, 8, 3], "#67615d", decals: { up: Array.new(3) { ".d..l..d.l" } }
      [[-7, 2], [-3, 3], [2, 2], [5, 2]].each do |x, w|
        cube [at.(x, w), 4, 5], [w, 2, 5], "#aaa49c"
      end
    end
    bone "#{side}Hand", [mid, 0, 4], parent: "#{side}Paw" do
      cube [at.(-5, 11), -2, -6], [11, 5, 10], SKIN,
           decals: { up: ["ss.ss.ss.ss", "s..s..s..s."] }
    end
    4.times do |i|
      x = -5 + (i * 3)
      long = [6, 7, 7, 6][i]
      bone "#{side}Finger#{i}", [at.(x, 2) + 1, 1, -6], parent: "#{side}Hand" do
        cube [at.(x, 2), -1, -6 - long], [2, 3, long], SKIN
      end
      bone "#{side}Tip#{i}", [at.(x, 2) + 1, 1, -6 - long], parent: "#{side}Finger#{i}" do
        cube [at.(x, 2), -1, -10 - long], [2, 3, 4], SKIN, decals: { up: ["ss"] }
        cube [at.(x, 2) + 0.5, 0, -13 - long], [1, 1, 3], "#e9dfc8"
      end
    end
    bone "#{side}Thumb", [at.(6, 1), 0, 0], parent: "#{side}Hand" do
      cube [at.(5, 3), -1, -6], [3, 3, 7], SKIN
      cube [at.(6, 1), 0, -9], [1, 1, 3], "#e9dfc8"
    end
  end
end

# --- Raccoon body: what the other player sees ----------------------------------

def raccoon(id, band:, fur: FUR, belly: "#cfc8bd")
  model id, "fighters/raccoon/body", "d" => "#67615d", "l" => "#aaa49c", "m" => "#2c2528", "e" => "#ffe27a", "u" => band do
    bone "body", [0, 5, 0] do
      cube [-4, 4, -3], [8, 9, 6], fur,
           decals: { south: fur_rows(8, 9, 5), east: fur_rows(6, 9, 6), west: fur_rows(6, 9, 7) }
      cube [-3, 5, -3.5], [6, 7, 1], belly
    end
    bone "head", [0, 13, 0], parent: "body" do
      cube [-5, 13, -5], [10, 8, 8], fur,
           decals: { north: ["..........", "..........", "..........", "wmmmddmmmw", "mmemmmmemm",
                             "mmemddmemm", "wwmw..wmww", ".ww....ww."],
                     up: fur_rows(10, 8, 8), south: fur_rows(10, 8, 9) }
      cube [-2, 13, -8], [4, 3, 3], "#f4efe6", decals: { north: [".mm.", "....", "...."], up: [".mm.", ".dd.", ".dd."] }
      cube [-5.5, 18, -5.5], [11, 2, 9], band # headband
      cube [-5, 21, -2], [3, 3, 2], fur, decals: { north: ["...", ".m.", ".m."] }
      cube [2, 21, -2], [3, 3, 2], fur, decals: { north: ["...", ".m.", ".m."] }
    end
    bone "knot", [0, 19, 3], parent: "head", rotation: [25, 0, 0] do
      cube [-2, 15, 3], [1, 5, 1], band
      cube [1, 14, 3], [1, 6, 1], band
    end
    { "left" => 4, "right" => -7 }.each do |side, x|
      bone "#{side}Arm", [x + 1.5, 12, 0], parent: "body" do
        cube [x, 7, -1], [3, 5, 3], fur
        cube [x, 4, -1], [3, 3, 3], "#3a3235"
      end
    end
    { "left" => 1, "right" => -4 }.each do |side, x|
      bone "#{side}Leg", [x + 1.5, 4, 0], parent: "body" do
        cube [x, 0, -2], [3, 4, 4], "#3a3235"
      end
    end
    bone "tail", [0, 6, 3], parent: "body", rotation: [-35, 0, 0] do
      5.times { |i| cube [-2, 5, 3 + (i * 3)], [4, 4, 3], i.even? ? fur : "#2c2528" }
    end
  end
end

raccoon "raccoon_body", band: "#e0463a"

# --- Practice dummy: a stand-in until we know who you really fight --------------

BURLAP = "#c9a873"
STITCH = "#8a6a42"
MITTEN = "#3f7fd0"

def weave(width, height)
  Array.new(height) { |y| Array.new(width) { |x| (x + (y * 2)) % 5 == 0 ? "s" : "." }.join }
end

model "dummy_body", "fighters/dummy/body", "s" => "#b8965f", "t" => STITCH, "W" => "#f4efe6", "R" => "#d83a3a" do
  bone "body", [0, 5, 0] do
    target = ["..........", "...RRRR...", "..RWWWWR..", ".RWWRRWWR.", ".RWRRRRWR.", ".RWRRRRWR.", ".RWWRRWWR.",
              "..RWWWWR..", "...RRRR...", ".........."]
    cube [-5, 5, -3], [10, 10, 6], BURLAP, decals: { north: target, south: weave(10, 10), east: weave(6, 10), west: weave(6, 10) }
    cube [-5.5, 4, -3.5], [11, 2, 7], STITCH # rope belt
  end
  bone "head", [0, 15, 0], parent: "body" do
    cube [-4, 15, -4], [8, 8, 8], BURLAP,
         decals: { north: ["........", "........", ".kt..tk.", ".tk..kt.", "........", ".t.t.t..", ".kkkkkk.", "..t.t.t."],
                   south: weave(8, 8), east: weave(8, 8), west: weave(8, 8) }
    cube [-1, 23, -1], [2, 2, 2], STITCH # tied-off top
    cube [-2, 25, -2], [4, 1, 4], BURLAP
  end
  { "left" => 5, "right" => -8 }.each do |side, x|
    bone "#{side}Arm", [x + 1.5, 14, 0], parent: "body" do
      cube [x, 8, -1], [3, 7, 3], BURLAP, decals: { north: weave(3, 7), south: weave(3, 7) }
      cube [x - 0.5, 4, -1.5], [4, 4, 4], MITTEN
      cube [x - 0.5, 8, -1.5], [4, 1, 4], "#f4efe6"
    end
  end
  { "left" => 1, "right" => -4 }.each do |side, x|
    bone "#{side}Leg", [x + 1.5, 5, 0], parent: "body" do
      cube [x, 0, -2], [3, 5, 4], BURLAP, decals: { north: weave(3, 5) }
    end
  end
end

model "dummy_hands", "fighters/dummy/hands", "s" => "#b8965f", "l" => "#5f9ae4" do
  { "right" => -1, "left" => 1 }.each do |side, dir|
    mid = 16 * dir
    at = ->(x, w) { dir == 1 ? mid - x - w : mid + x }
    bone "#{side}Paw", [mid, 0, 26] do
      cube [at.(-5, 10), -4, 6], [10, 9, 40], BURLAP, decals: { up: weave(10, 40), east: weave(40, 9), west: weave(40, 9) }
      cube [at.(-6, 12), -5, 3], [12, 11, 5], "#f4efe6", decals: { up: Array.new(5) { "l..l..l..l.." } }
    end
    bone "#{side}Hand", [mid, 0, 4], parent: "#{side}Paw" do
      cube [at.(-5, 11), -3, -7], [11, 7, 11], MITTEN, decals: { up: Array.new(11) { |y| y.even? ? "..l..l..l.." : "" } }
    end
    bone "#{side}Finger1", [mid, 0, -7], parent: "#{side}Hand" do
      cube [at.(-5, 11), -3, -13], [11, 6, 6], MITTEN, decals: { up: Array.new(6) { |y| y.odd? ? "..l..l..l.." : "" } }
    end
    bone "#{side}Tip1", [mid, 0, -13], parent: "#{side}Finger1" do
      cube [at.(-4, 9), -3, -17], [9, 5, 4], MITTEN
    end
    bone "#{side}Thumb", [at.(6, 1), 0, 0], parent: "#{side}Hand" do
      cube [at.(5, 4), -2, -7], [4, 5, 8], MITTEN
    end
  end
end

wanted = ARGV
selected = MODELS.select { |m| wanted.empty? || wanted.any? { |w| m.id.include?(w) } }
puts "Building #{selected.size} model(s):"
selected.each(&:build!)
