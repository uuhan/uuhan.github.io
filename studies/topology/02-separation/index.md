---
title: 紧致性与分离公理
series: 点集拓扑研习笔记
slug: studies/topology/separation
description: Hausdorff 条件只能分开两个点。如何用两次有限子覆盖，把它提升为两个闭集的分离？
---

## 先固定一个点

在 Hausdorff 空间里，任意两个不同的点都有互不相交的开邻域。现在把其中一个点换成一整个紧集 $K$。困难在于：每换一个 $y\in K$，给固定点 $x$ 挑出的邻域也可能要换。

::: lemma point-compact 点与紧集的分离
设 $X$ 是 Hausdorff 空间，$K\subseteq X$ 紧，$x\notin K$。则存在不交的开集 $U,V$，使得 $x\in U$ 且 $K\subseteq V$。
:::

::: proof
若 $K=\varnothing$，取 $U=X$、$V=\varnothing$ 即可。否则，对每个 $y\in K$ 取不交的开邻域 $U_y\ni x$ 和 $V_y\ni y$。由 @ref(compactness)，从所有 $V_y$ 中选出有限个 $V_{y_1},\ldots,V_{y_m}$ 覆盖 $K$。在两边做不同的运算：

$$
U=\bigcap_{j=1}^{m}U_{y_j},\qquad
V=\bigcup_{j=1}^{m}V_{y_j}.
$$

两个集合都是开的。点 $x$ 在每个 $U_{y_j}$ 里，所以也在它们的交里。任取 $z\in V$，它至少属于一个 $V_{y_j}$，因而不在对应的 $U_{y_j}$ 里，更不可能在 $U$ 里。
:::

## 为什么不能直接取交

在实数轴上，每个 $(-1/n,1/n)$ 都是零点的开邻域。可是

$$
\bigcap_{n=1}^{\infty}(-1/n,1/n)=\{0\}.
$$

右边不是开集。引理中紧致性真正帮忙的地方，是让 $x$ 这一侧只需取**有限**交，从而保住开性。

## 再把点换成闭集

::: theorem compact-hausdorff-normal 紧 Hausdorff 空间是正规空间
若 $A,B$ 是紧 Hausdorff 空间 $X$ 中两个不交的闭集，则它们有互不相交的开邻域。[^normal]
:::

::: proof
由 @ref(closed-subset)，$A$ 与 $B$ 都是紧的。若其中之一为空，取空集与 $X$ 即可。

对每个 $a\in A$，把 @ref(point-compact) 用在 $a$ 和 $B$ 上，得到不交的开集 $U_a\ni a$ 与 $V_a\supseteq B$。再用 $A$ 的紧致性，选出覆盖 $A$ 的有限个 $U_{a_i}$。令

$$
U=\bigcup_{i=1}^{r}U_{a_i},\qquad
V=\bigcap_{i=1}^{r}V_{a_i}.
$$

这次取交的是 $B$ 这一侧。每个 $V_{a_i}$ 都含有整个 $B$，而且 $V$ 与每个选中的 $U_{a_i}$ 都不相交。于是 $U,V$ 正是所求的两个开集。
:::

两次论证有同一个诀窍：要照顾许多不同的点，就取并；要同时满足若干限制，就取交。紧致性让后一件事只需做有限次。

[^normal]: 这里正规还要求单点集闭；Hausdorff 条件已经保证这一点。参见 James R. Munkres, Topology, 2nd ed., Prentice Hall, 2000, §§31–32。
