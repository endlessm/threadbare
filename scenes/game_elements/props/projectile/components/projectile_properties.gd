# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
class_name ProjectileProperties
extends Resource
## @experimental
##
## Properties of the thrown projectiles
##
## This resource holds the properties that throwers, such as [ThrowProjectileBehavior] and
## [ThrowingEnemy], give to each [Projectile] they throw. Share one between throwers to make
## them throw alike, or give each thrower its own.

## The speed of the [Projectile] initial impulse and of its bouncing impulse.
@export_range(10., 100., 5., "or_greater", "or_less", "suffix:m/s") var speed: float = 30.0

## The life span of the [Projectile].
@export_range(0., 10., 0.1, "or_greater", "suffix:s") var duration: float = 5.0

## If true, the [Projectile] constantly adjusts itself to go to the target.
@export var follows_target: bool = false


## Give these properties to [param projectile], thrown at [param target].
func apply_to(projectile: Projectile, target: Node2D) -> void:
	projectile.speed = speed
	projectile.duration = duration
	if follows_target:
		projectile.node_to_follow = target
