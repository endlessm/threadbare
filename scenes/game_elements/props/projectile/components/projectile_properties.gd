# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
class_name ProjectileProperties
extends Resource
## @experimental
##
## Properties of projectiles
##
## This resource holds how a [Projectile] moves and how long it lives. Each projectile scene can
## have its own, in [member Projectile.properties]. Throwers such as [ThrowProjectileBehavior]
## and [ThrowingEnemy] can give theirs to each projectile they throw instead. Share one between
## throwers to make them throw alike, or give each thrower its own.

## The speed of the [Projectile] initial impulse and of its bouncing impulse.
@export_range(10., 100., 5., "or_greater", "or_less", "suffix:m/s") var speed: float = 30.0

## The speed after the [Projectile] gets hit.
@export_range(10., 100., 5., "or_greater", "or_less", "suffix:m/s") var hit_speed: float = 100.0

## The fraction of [member speed] that the [Projectile] moves at while slowed down, see
## [method Projectile.slow_down]. Also after being repelled, so it's never relative to
## [member hit_speed].
@export_range(0.0, 1.0, 0.05) var slowdown_factor: float = 0.1

## How fast the [Projectile] speeds up to its current speed: [member speed], [member hit_speed],
## or [member speed] multiplied by [member slowdown_factor] while slowed down. For example, after
## [code]slow_down(false)[/code].
@export_range(10, 4000, 10, "or_greater", "suffix:px/s²") var speed_step: float = 400.0

## How fast the [Projectile] slows down to its current speed, when it's faster. For example,
## after [code]slow_down(true)[/code].
@export_range(10, 4000, 10, "or_greater", "suffix:px/s²") var slowdown_step: float = 400.0

## The life span of the [Projectile].
@export_range(0., 10., 0.1, "or_greater", "suffix:s") var duration: float = 5.0

## If true, the thrower sets its target as the [member Projectile.node_to_follow], so the
## [Projectile] constantly adjusts itself to go to the target.
@export var follows_target: bool = false


## Give these properties to [param projectile], thrown at [param target].
func apply_to(projectile: Projectile, target: Node2D) -> void:
	projectile.properties = self
	if follows_target:
		projectile.node_to_follow = target
