module.exports = {
  printWidth: 110,
  tabWidth: 2,
  endOfLine: "lf",
  proseWrap: "preserve",
  plugins: [require.resolve("@shopify/prettier-plugin-liquid", { paths: [__dirname + "/.quality"] })],
  overrides: [{ files: ["*.html", "*.htm"], options: { parser: "liquid-html" } }],
};
