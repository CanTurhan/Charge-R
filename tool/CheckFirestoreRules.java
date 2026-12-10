import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Locale;
import com.google.firebase.rules.v1.Source;
import com.google.firebase.rules.v1.File;
import com.google.cloud.datastore.emulator.impl.rules.EmulatorRulesCompiler;
import com.google.gson.JsonParser;
import com.google.re2j.Pattern;

// Optional offline validation against the cached Firestore emulator compiler.
// This does not test Firestore document authorization or start a network server.
class CheckFirestoreRules {
  public static void main(String[] args) throws Exception {
    String rules = Files.readString(Path.of(args[0]));
    var source = Source.newBuilder().addFiles(File.newBuilder().setName("firestore.rules").setContent(rules)).build();
    var compiled = EmulatorRulesCompiler.makeAuthorizer(source, null, null);
    for (var issue : compiled.issues()) System.out.println(issue);
    compiled.checkCompilationSucceeded();
    var folds = JsonParser.parseString(Files.readString(Path.of(args[1]))).getAsJsonObject().getAsJsonObject("folds");
    var patterns = new java.util.ArrayList<String>();
    for (String line : rules.split("\n")) {
      if (line.contains("!normalized.matches(")) {
        patterns.add(JsonParser.parseString(line.substring(line.indexOf(".matches(") + 9, line.lastIndexOf(")"))).getAsString());
      }
    }
    if (patterns.isEmpty()) throw new IllegalStateException("Generated moderation helper missing");
    var rejected = patterns.stream().map(Pattern::compile).toList();
    var allowed = Pattern.compile("^[a-z0-9\\s\\p{P}\\p{S}]+$");
    var vectors = JsonParser.parseString(Files.readString(Path.of(args[2]))).getAsJsonArray();
    int checked = 0;
    for (var vector : vectors) {
      String original = vector.getAsJsonObject().get("text").getAsString();
      String text = original.replace("İ", "i").replace("I", "i").toLowerCase(Locale.ROOT);
      for (var entry : folds.entrySet()) text = Pattern.compile(entry.getKey()).matcher(text).replaceAll(entry.getValue().getAsString());
      text = text.replace("\uFE0F", "");
      boolean containsBlockedTerm = false;
      for (var blocked : rejected) containsBlockedTerm |= blocked.matcher(text).matches();
      boolean accepted = !text.trim().isEmpty() && original.length() <= 1000
        && allowed.matcher(text).matches() && !containsBlockedTerm;
      boolean expected = vector.getAsJsonObject().get("allowed").getAsBoolean();
      if (accepted != expected) throw new AssertionError("Moderation vector " + checked + " did not match expected publication outcome: " + text);
      checked++;
    }
    System.out.println("Rules compiled; " + checked + " server RE2 moderation vectors passed.");
    System.out.println("Document authorization/transaction emulator tests were not run by this check.");
  }
}
