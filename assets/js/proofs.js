// An edition-local view of the author's selected blueprint edges. Never infer
// dependencies from prose, and never execute markup from proof text or Lean.
(() => {
    const data = document.querySelector('template[data-paper-proofs]');
    if (!data) return;
    let snapshot;
    try {
        snapshot = JSON.parse(data.content.textContent);
    } catch {
        return; // A broken optional attachment must not hide the article.
    }
    if (snapshot?.slug !== data.dataset.slug || String(snapshot.version) !== data.dataset.version ||
        !Array.isArray(snapshot.nodes)) return;

    const nodes = new Map();
    for (const item of snapshot.nodes) {
        if (typeof item?.id !== 'string' || !Array.isArray(item.dependsOn)) continue;
        const block = document.getElementById(item.id);
        if (!block?.matches('article .statement') || !block.firstElementChild) continue;
        const label = block.firstElementChild.textContent.trim();
        nodes.set(item.id, { item, block, label, parents: [], children: [] });
    }
    if (!nodes.size) return;
    for (const node of nodes.values()) {
        for (const id of new Set(node.item.dependsOn)) {
            const parent = nodes.get(id);
            if (!parent || parent === node) continue;
            node.parents.push(parent);
            parent.children.push(node);
        }
    }

    function element(tag, cls, text) {
        const el = document.createElement(tag);
        if (cls) el.className = cls;
        if (text) el.textContent = text;
        return el;
    }
    function button(label, action, cls) {
        const el = element('button', cls, label);
        el.type = 'button';
        el.addEventListener('click', action);
        return el;
    }
    function has(value) {
        return typeof value === 'string' && value.trim() !== '';
    }
    function proofText(text) {
        const p = element('div', 'proof-text');
        // Treat everything but delimited math as literal text, including HTML.
        const math = /```[\s\S]*?```|`[^`\n]+`|\$\$([\s\S]+?)\$\$|(?<!\\)\$([^$\n]+?)\$|\\\(([\s\S]+?)\\\)|\\\[([\s\S]+?)\\\]/g;
        let end = 0;
        for (const match of text.matchAll(math)) {
            p.append(text.slice(end, match.index));
            if (match[0].startsWith('`') || !window.katex) {
                p.append(match[0]);
            } else {
                const span = element('span');
                katex.render(match[1] ?? match[2] ?? match[3] ?? match[4], span, {
                    displayMode: !!(match[1] || match[4]), throwOnError: false, trust: false,
                });
                p.append(span);
            }
            end = match.index + match[0].length;
        }
        p.append(text.slice(end));
        return p;
    }

    const small = matchMedia('(max-width: 62rem)');
    const aside = document.querySelector('.reader > aside');
    const dialog = element('dialog', 'proof-dialog');
    dialog.setAttribute('aria-label', '证明脉络');
    const panel = element('section', 'proof-panel');
    const header = element('header');
    const picker = element('select');
    picker.setAttribute('aria-label', '选择数学块');
    const content = element('div', 'proof-content');
    header.append(element('strong', '', '证明脉络'), picker,
        button('关闭', () => dialog.close(), 'proof-close'));
    panel.append(header, content);
    aside.prepend(panel);
    document.body.append(dialog);
    document.body.classList.add('with-proofs');
    dialog.addEventListener('close', () => { if (!dialog.open) aside.prepend(panel); });
    small.addEventListener('change', () => { if (!small.matches && dialog.open) dialog.close(); });

    function siblings(links, direction) {
        const row = element('div', 'proof-row');
        for (const node of links) {
            row.append(button(node.label, () => show(node, 'graph')));
        }
        const caption = element('small', 'proof-arrow', direction);
        return direction === '直接依据' ? [row, caption] : [caption, row];
    }

    let active;
    function show(node, view) {
        active?.block.classList.remove('proof-current');
        active = node;
        node.block.classList.add('proof-current');
        picker.value = node.item.id;
        const graph = element('div', 'proof-graph');
        if (node.parents.length) graph.append(...siblings(node.parents, '直接依据'));
        const locate = element('a', 'proof-center', node.label);
        locate.href = '#' + encodeURIComponent(node.item.id);
        locate.append(element('span', '', '定位正文 ↗'));
        locate.addEventListener('click', () => {
            if (dialog.open) dialog.close();
        });
        graph.append(locate);
        if (node.children.length) graph.append(...siblings(node.children, '用于'));
        graph.append(element('small', 'proof-hint', '仅显示随稿附带的蓝图关系，不代表 Lean 依赖。'));

        // Reuse the actual edition's statement, numbering and typeset math.
        const claim = node.block.cloneNode(true);
        claim.className = 'proof-claim';
        claim.removeAttribute('id');
        claim.querySelector('.proof-tools')?.remove();
        for (const el of claim.querySelectorAll('[id]')) el.removeAttribute('id');
        for (const link of claim.querySelectorAll('a')) link.replaceWith(...link.childNodes);
        content.replaceChildren(graph, claim);
        const { proof, lean, check } = node.item;
        if (has(proof)) content.append(element('h3', '', '证明'), proofText(proof));
        const details = element('details', 'proof-lean');
        if (has(lean) || has(check)) {
            details.open = view === 'lean' || !has(proof);
            details.append(element('summary', '', has(lean) ? 'Lean 源码' : 'Lean 检查记录'));
            if (has(lean)) {
                const pre = element('pre', '', lean);
                pre.tabIndex = 0;
                details.append(pre);
            }
            if (has(check)) details.append(element('p', '', '关联修订的检查记录：' + check),
                element('small', '', '历史记录，仅供查阅，不代表整篇文章通过验证。'));
            content.append(details);
        }
        if (view && small.matches && !dialog.open) {
            dialog.append(panel);
            dialog.showModal();
        }
        // The desktop sidebar can be scrolled down to the article's TOC.
        if (!small.matches) aside.scrollTop = 0;
        if (view) picker.focus({ preventScroll: true });
        const start = view === 'lean' ? details : view === 'proof' ? claim : graph;
        content.scrollTop = start.offsetTop - graph.offsetTop;
    }

    function target() {
        try { return nodes.get(decodeURIComponent(location.hash.slice(1))); }
        catch { return undefined; }
    }
    for (const node of nodes.values()) {
        picker.add(new Option(node.label, node.item.id));
        const tools = element('div', 'proof-tools');
        if (has(node.item.proof)) tools.append(button('查看证明', () => show(node, 'proof')));
        if (has(node.item.lean)) tools.append(button('Lean 源码', () => show(node, 'lean')));
        tools.append(button('证明脉络', () => show(node, 'graph')));
        node.block.append(tools);
    }
    picker.addEventListener('change', () => show(nodes.get(picker.value), 'graph'));
    document.querySelector('.editions').append(button('证明脉络', () => show(active, 'graph')));
    window.addEventListener('hashchange', () => {
        const next = target();
        if (next && next !== active) show(next);
    });
    const ordered = [...nodes.values()];
    show(target() || ordered.find(n => n.parents.length && n.children.length) ||
        ordered.find(n => has(n.item.proof) || has(n.item.lean)) || ordered[0]);
})();
