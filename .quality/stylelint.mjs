import { readFile } from "node:fs/promises";
import stylelint from "stylelint";

const files = process.argv.slice(2);
for (const file of files) {
  const sass = file.endsWith(".scss");
  const code = await readFile(file, "utf8");
  // Jekyll removes front matter before compilation. Keep its line numbers in diagnostics.
  const body = code.replace(/^---[ \t]*\r?\n[\s\S]*?^---[ \t]*\r?$/m, (s, offset) =>
    offset === 0 ? s.replace(/[^\n]/g, "") : s,
  );
  const theme = file === "_sass/minimal-light.scss";
  const report = await stylelint.lint({
    code: body,
    codeFilename: file,
    configBasedir: import.meta.dirname,
    formatter: "string",
    config: {
      extends: [sass ? "stylelint-config-recommended-scss" : "stylelint-config-recommended"],
      // Minimal Light defines these custom elements and uses the older word-wrap alias.
      rules: theme
        ? {
            "selector-type-no-unknown": [
              true,
              {
                ignoreTypes: [
                  "position",
                  "email",
                  "autocolor",
                  "lightonly",
                  "darkonly",
                  "education",
                  "papertitle",
                ],
              },
            ],
            "property-no-deprecated": [true, { ignoreProperties: ["word-wrap"] }],
          }
        : {},
    },
  });
  if (report.report) process.stderr.write(report.report);
  if (report.errored) process.exitCode = 1;
}
