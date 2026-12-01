namespace :codex do
  namespace :timeline do
    desc "Import Codex timeline eras/entries from db/timeline/*.yml (upsert by slug). PRUNE=1 deletes entries " \
         "no longer in the YAML."
    task import: :environment do
      result = Codex::TimelineImporter.new(prune: ENV["PRUNE"] == "1").call
      puts result.summary
    rescue Codex::TimelineImporter::Error => e
      abort "Timeline import failed (nothing was changed): #{e.message}"
    end
  end
end
