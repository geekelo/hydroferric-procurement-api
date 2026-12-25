require "open3"
require "tmpdir"
require "json"

# Runs the procurement reducer so Rails stays the system of record
# without duplicating domain rules in Ruby.
class DomainEngine
  class Error < StandardError; end

  SCRIPT = Rails.root.join("scripts/apply-action.mjs")

  def self.seed_payload
    stdout, stderr, status = Open3.capture3(node_bin, SCRIPT.to_s, "--seed")
    raise Error, stderr.presence || "Failed to build seed workspace" unless status.success?

    JSON.parse(stdout)
  end

  def self.hydrate(state)
    Dir.mktmpdir("hydroferric-hydrate") do |dir|
      state_path = File.join(dir, "state.json")
      out_path = File.join(dir, "out.json")
      File.write(state_path, JSON.generate(state))
      stdout, stderr, status = Open3.capture3(node_bin, SCRIPT.to_s, "--hydrate", state_path, out_path)
      raise Error, stderr.presence || stdout.presence || "Domain hydrate failed" unless status.success?

      JSON.parse(File.read(out_path))
    end
  end

  def self.apply(state, action)
    Dir.mktmpdir("hydroferric-domain") do |dir|
      state_path = File.join(dir, "state.json")
      action_path = File.join(dir, "action.json")
      out_path = File.join(dir, "out.json")
      File.write(state_path, JSON.generate(state))
      File.write(action_path, JSON.generate(action))
      stdout, stderr, status = Open3.capture3(node_bin, SCRIPT.to_s, state_path, action_path, out_path)
      raise Error, stderr.presence || stdout.presence || "Domain engine failed" unless status.success?

      JSON.parse(File.read(out_path))
    end
  end

  def self.node_bin
    ENV.fetch("HYDROFERRIC_NODE") { "node" }
  end
end
