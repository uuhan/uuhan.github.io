---
title: 紧空间上的连续双射何时是同胚？
slug: papers/compact-bijection
kind: paper
draft: true
author: 写作示例
abstract: 从闭集的像出发，证明由紧空间到 Hausdorff 空间的连续双射必为同胚，并用半开区间说明紧致性条件的作用。
keywords: 紧致性，Hausdorff 空间，闭映射，同胚
---

## 闭集的像

连续性直接控制的是开集的原像。要研究逆映射的连续性，反过来看闭集的像更方便。

::: lemma closed-map 闭映射判据
设 $X$ 紧，$Y$ 是 Hausdorff 空间。连续映射 $f:X\to Y$ 把闭集映为闭集。
:::

::: proof
若 $F$ 在 $X$ 中闭，则 $F$ 紧。连续像 $f(F)$ 也紧，而 Hausdorff 空间中的紧子集是闭集。[^compact]
:::

## 逆映射的连续性

::: theorem inverse 连续双射判据
在 @ref(closed-map) 的条件下，若 $f$ 还是双射，则 $f$ 是同胚。
:::

::: proof
记逆映射为 $g:Y\to X$。对任意闭集 $F\subseteq X$，有 $g^{-1}(F)=f(F)$。由 @ref(closed-map)，右边是闭集，故 $g$ 连续。
:::

## 半开区间的反例

如果去掉 @ref(inverse) 中的紧致性假设，可以把半开区间绕成一圈：

$$f:[0,1)\to S^1,\qquad t\mapsto e^{2\pi i t}.$$

这是连续双射。但取 $t_n=1-1/n$，则 $f(t_n)\to 1$，而 $t_n$ 并不收敛到 $f^{-1}(1)=0$。逆映射在接缝处不连续。

[^compact]: 关于紧子集与闭集的关系及连续像的紧致性，参见 James R. Munkres, Topology, 2nd ed., Prentice Hall, 2000, §26。
