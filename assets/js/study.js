const page = location.pathname.replace(/\/$/, "/index.html");
for (const link of document.querySelectorAll("aside ol a")) {
    if (link.pathname === page) link.setAttribute("aria-current", "page");
}

// MD4C already separated TeX from prose and escaped it for HTML.
for (const equation of document.querySelectorAll("x-equation")) {
    katex.render(equation.textContent, equation, {
        displayMode: equation.getAttribute("type") === "display",
        throwOnError: false,
    });
}

const printPaper = document.querySelector("[data-print-paper]");
if (printPaper) {
    printPaper.hidden = false;
    printPaper.addEventListener("click", () => window.print());
}
