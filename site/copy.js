// Adds a Copy button to each block of code. Without this script the page has no buttons, only text.
for (const box of document.querySelectorAll(".code")) {
  const button = document.createElement("button");
  const label = (text) => { button.textContent = text; };
  let timer;
  button.type = "button";
  button.setAttribute("aria-live", "polite");
  label("Copy");
  button.addEventListener("click", async () => {
    try {
      await navigator.clipboard.writeText(box.querySelector("code").textContent);
      label("Copied");
    } catch {
      getSelection().selectAllChildren(box.querySelector("code"));
      label("Selected");
    }
    clearTimeout(timer);
    timer = setTimeout(label, 2000, "Copy");
  });
  box.append(button);
}
