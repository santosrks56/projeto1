## LogicaSamurai.gd
## Samurai renegado: movimento no chão instantâneo; no ar, controle horizontal limitado (Castlevania).
## Visual: AnimatedSprite2D + SpriteFrames (montagem automática a partir de folha em grade).
## Depende de: PlayerStats, PlayerCombat, CharacterBody2D

extends CharacterBody2D
class_name SamuraiRenegado

enum Estado { PARADO, CORRENDO, PULO, QUEDA, ATAQUE, DANO, DASH_SOMBRA }

## --- Castlevania-ish ---
const VELOCIDADE_MAX_TERRA: float = 190.0
const ACELERACAO_AR: float = 220.0
const VELOCIDADE_PULO: float = -455.0
const VELOCIDADE_QUEDA_MAX: float = 720.0
const GRAVIDADE_MULTIPLICADOR: float = 1.12

const VELOCIDADE_DASH: float = 620.0
const DURACAO_DASH: float = 0.22
const TEMPO_RECARGA_DASH: float = 1.15
const CUSTO_SANGUE_DASH: int = 0

const TEMPO_COIOTE: float = 0.05
const TEMPO_DANO: float = 0.4
const TEMPO_INVENCIBILIDADE: float = 1.35

## Folha inteira (troca no Inspector por protagonista.png, rip, etc.)
@export var folha_sprites: Texture2D = preload("res://ProjetoPrincipal/Texturas/MC.png")
@export var colunas_grade: int = 7
@export var linhas_grade: int = 2
## Se ligado, recria SpriteFrames no _ready (desligue se for usar SpriteFrames pintado no editor no node Personagem)
@export var montar_frames_automatico: bool = true

var estado_atual: Estado = Estado.PARADO
var gravidade_modificada: float

var posicao_reset: Vector2
var evento: bool = false

var habilidades: Array[StringName] = [&"dash_sombra"]
var estava_no_chao: bool = false
var tempo_no_ar: float = 0.0
var timer_dash: float = 0.0
var cooldown_dash: float = 0.0

var invencivel: bool = false
var timer_invencibilidade: float = 0.0

@onready var stats: PlayerStats = $PlayerStats
@onready var combate: PlayerCombat = $PlayerCombat
@onready var personagem: AnimatedSprite2D = $Personagem


func _ready() -> void:
	stats.morreu.connect(_ao_jogador_morrer)
	if montar_frames_automatico:
		personagem.sprite_frames = _montar_sprite_frames_da_grade()
	if personagem.sprite_frames and personagem.sprite_frames.has_animation(&"Parado"):
		personagem.play(&"Parado")
	ao_entrar()
	gravidade_modificada = float(ProjectSettings.get_setting("physics/2d/default_gravity", 980)) * GRAVIDADE_MULTIPLICADOR


func _montar_sprite_frames_da_grade() -> SpriteFrames:
	var sf := SpriteFrames.new()
	var tex: Texture2D = folha_sprites
	if tex == null or colunas_grade < 1 or linhas_grade < 1:
		return sf

	var cw: int = tex.get_width() / colunas_grade
	var ch: int = tex.get_height() / linhas_grade

	_add_animacao_grade(sf, tex, &"Parado", [0], cw, ch, true, 0.15)
	_add_animacao_grade(sf, tex, &"Corrida", [1, 2, 3, 4, 5, 6], cw, ch, true, 0.1)
	_add_animacao_grade(sf, tex, &"Pulo", [6, 7, 8], cw, ch, false, 0.1)
	_add_animacao_grade(sf, tex, &"Queda", [10, 11, 12], cw, ch, true, 0.1)
	_add_animacao_grade(sf, tex, &"Ataque", [11, 12, 13, 0], cw, ch, false, 0.1)
	return sf


func _add_animacao_grade(
	sf: SpriteFrames,
	tex: Texture2D,
	nome: StringName,
	indices: Array,
	cw: int,
	ch: int,
	loop: bool,
	duracao_quadro: float
) -> void:
	if sf.has_animation(nome):
		sf.remove_animation(nome)
	sf.add_animation(nome)
	sf.set_animation_loop(nome, loop)
	for idx in indices:
		var i: int = int(idx)
		var at: AtlasTexture = _celula_atlas(tex, i, cw, ch)
		sf.add_frame(nome, at, duracao_quadro)


func _celula_atlas(tex: Texture2D, indice: int, cw: int, ch: int) -> AtlasTexture:
	var cx: int = indice % colunas_grade
	var cy: int = indice / colunas_grade
	var at := AtlasTexture.new()
	at.atlas = tex
	at.region = Rect2(cx * cw, cy * ch, cw, ch)
	at.filter_clip = true
	return at


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y = minf(velocity.y + gravidade_modificada * delta, VELOCIDADE_QUEDA_MAX)

	_processar_timers(delta)

	if evento:
		return

	if cooldown_dash > 0.0:
		cooldown_dash = maxf(0.0, cooldown_dash - delta)

	if Input.is_action_just_pressed(&"dash") and estado_atual not in [Estado.DASH_SOMBRA, Estado.DANO, Estado.ATAQUE]:
		if cooldown_dash <= 0.0 and stats.vida_atual > CUSTO_SANGUE_DASH:
			mudar_estado(Estado.DASH_SOMBRA)

	match estado_atual:
		Estado.PARADO, Estado.CORRENDO, Estado.PULO, Estado.QUEDA:
			_processar_movimento(delta)
			_processar_combate()
		Estado.ATAQUE:
			_processar_movimento_ataque(delta)
		Estado.DASH_SOMBRA:
			_processar_dash_sombra()
		Estado.DANO:
			_processar_knockback(delta)

	move_and_slide()
	_atualizar_estado()


func _processar_movimento(delta: float) -> void:
	if not is_on_floor():
		tempo_no_ar += delta
	else:
		tempo_no_ar = 0.0

	if Input.is_action_just_pressed(&"jump") and (is_on_floor() or tempo_no_ar < TEMPO_COIOTE):
		velocity.y = VELOCIDADE_PULO

	var direcao: float = Input.get_axis(&"move_left", &"move_right")
	var alvo_vx: float = direcao * VELOCIDADE_MAX_TERRA

	if is_on_floor():
		if direcao != 0.0:
			velocity.x = alvo_vx
			personagem.flip_h = direcao < 0.0
			_criar_efeito_fantasma(Color(0.25, 0.0, 0.05, 0.35))
		else:
			velocity.x = 0.0
	else:
		if direcao != 0.0:
			velocity.x = move_toward(velocity.x, alvo_vx, ACELERACAO_AR * delta)
			personagem.flip_h = direcao < 0.0

	estava_no_chao = is_on_floor()


func _processar_dash_sombra() -> void:
	velocity.y = 0.0
	velocity.x = (-1.0 if personagem.flip_h else 1.0) * VELOCIDADE_DASH
	_criar_efeito_fantasma(Color(0.05, 0.05, 0.12, 0.85), true)


func _processar_movimento_ataque(delta: float) -> void:
	if not is_on_floor():
		velocity.y = minf(velocity.y + gravidade_modificada * delta, VELOCIDADE_QUEDA_MAX)
	else:
		velocity.x = 0.0


func _processar_knockback(delta: float) -> void:
	if not is_on_floor():
		velocity.y += gravidade_modificada * delta
	velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)


func _processar_combate() -> void:
	if Input.is_action_just_pressed(&"attack") and combate.pode_atacar:
		mudar_estado(Estado.ATAQUE)


func _atualizar_estado() -> void:
	if estado_atual == Estado.ATAQUE:
		if not combate.esta_em_ataque():
			if absf(Input.get_axis(&"move_left", &"move_right")) > 0.1:
				mudar_estado(Estado.CORRENDO)
			else:
				mudar_estado(Estado.PARADO)
		return

	if estado_atual == Estado.DANO or estado_atual == Estado.DASH_SOMBRA:
		return

	var novo_estado: Estado = Estado.PARADO
	if not is_on_floor():
		novo_estado = Estado.PULO if velocity.y < 0.0 else Estado.QUEDA
	elif absf(velocity.x) > 12.0:
		novo_estado = Estado.CORRENDO

	if novo_estado != estado_atual:
		mudar_estado(novo_estado)


func mudar_estado(novo_estado: Estado) -> void:
	if estado_atual == novo_estado and novo_estado != Estado.ATAQUE:
		return

	estado_atual = novo_estado

	match estado_atual:
		Estado.PARADO:
			personagem.play(&"Parado")
		Estado.CORRENDO:
			personagem.play(&"Corrida")
		Estado.PULO:
			personagem.play(&"Pulo")
		Estado.QUEDA:
			personagem.play(&"Queda")
		Estado.ATAQUE:
			personagem.play(&"Ataque")
			combate.executar_ataque()
		Estado.DASH_SOMBRA:
			if personagem.sprite_frames and personagem.sprite_frames.has_animation(&"Parado"):
				personagem.play(&"Parado")
			invencivel = true
			timer_invencibilidade = TEMPO_INVENCIBILIDADE
			timer_dash = DURACAO_DASH
			cooldown_dash = TEMPO_RECARGA_DASH
		Estado.DANO:
			if personagem.sprite_frames and personagem.sprite_frames.has_animation(&"Parado"):
				personagem.play(&"Parado")


func _processar_timers(delta: float) -> void:
	if estado_atual == Estado.DASH_SOMBRA:
		timer_dash -= delta
		if timer_dash <= 0.0:
			invencivel = false
			velocity.x = 0.0
			if not is_on_floor():
				mudar_estado(Estado.QUEDA)
			else:
				if absf(Input.get_axis(&"move_left", &"move_right")) > 0.1:
					mudar_estado(Estado.CORRENDO)
				else:
					mudar_estado(Estado.PARADO)

	if invencivel and estado_atual != Estado.DASH_SOMBRA:
		timer_invencibilidade -= delta
		personagem.modulate.a = 0.5 if Engine.get_frames_drawn() % 4 < 2 else 1.0
		if timer_invencibilidade <= 0.0:
			invencivel = false
			personagem.modulate.a = 1.0


func _criar_efeito_fantasma(cor: Color, intenso: bool = false) -> void:
	var frequencia: int = 2 if intenso else 4
	if Engine.get_frames_drawn() % frequencia != 0:
		return

	var sf: SpriteFrames = personagem.sprite_frames
	if sf == null:
		return
	var tex: Texture2D = sf.get_frame_texture(personagem.animation, personagem.frame)
	if tex == null:
		return

	var fantasma: Sprite2D = Sprite2D.new()
	fantasma.texture = tex
	fantasma.centered = personagem.centered
	fantasma.offset = personagem.offset
	fantasma.flip_h = personagem.flip_h
	fantasma.global_position = personagem.global_position
	fantasma.scale = personagem.scale
	fantasma.modulate = cor

	get_parent().add_child(fantasma)

	var tween: Tween = create_tween()
	tween.tween_property(fantasma, "modulate:a", 0.0, 0.28)
	tween.tween_callback(fantasma.queue_free)


func receber_dano(quantidade: int, direcao_dano: float = 0.0) -> void:
	if invencivel:
		return
	stats.receber_dano(quantidade)
	if get_node_or_null("/root/EfeitosMundo"):
		get_node("/root/EfeitosMundo").tremer_tela(4.0, 0.15)

	if stats.vida_atual > 0:
		invencivel = true
		timer_invencibilidade = TEMPO_INVENCIBILIDADE
		mudar_estado(Estado.DANO)
		velocity.y = -200.0
		velocity.x = direcao_dano * 300.0

		await get_tree().create_timer(TEMPO_DANO).timeout
		if estado_atual == Estado.DANO:
			if not is_on_floor():
				mudar_estado(Estado.QUEDA)
			else:
				if absf(Input.get_axis(&"move_left", &"move_right")) > 0.1:
					mudar_estado(Estado.CORRENDO)
				else:
					mudar_estado(Estado.PARADO)


func morrer() -> void:
	stats.resetar_checkpoint()
	position = posicao_reset
	Game.get_singleton().load_room(MetSys.get_current_room_id())
	mudar_estado(Estado.PARADO)


func ao_entrar() -> void:
	posicao_reset = position


func _ao_jogador_morrer() -> void:
	morrer()
