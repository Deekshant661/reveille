package dev.reveille.mission

/** Port of `lib/domain/rep/diagnostics.dart`'s gate keys. */
object Gate {
    const val TRACKING = "tracking"
    const val DEPTH = "depth"
    const val TIMING = "timing"
    const val FORM = "form"
    const val AGREEMENT = "agreement"
}

/** Port of `RepDiagnostics`. Everything the Phase 5 tuning HUD needs. */
data class RepDiagnostics(
    val phase: RepPhase,
    val depth: Double? = null,
    val primaryAngle: Double? = null,
    val gates: Map<String, Boolean> = emptyMap(),
    val signals: Map<String, Double> = emptyMap(),
    val displacement: Double? = null,
    val lockedSide: String? = null,
    val sideMargin: Double? = null,
    val landmarkConfidence: Map<Int, Double> = emptyMap(),
)

/**
 * Kotlin port of `lib/domain/rep/rep_state_machine.dart`.
 *
 * Line-for-line with the Dart original wherever possible, deliberately: this
 * is a port, and cleverness here buys nothing and risks divergence.
 */
class RepStateMachine(
    private val profile: ExerciseProfile,
    private val repTarget: Int,
) {
    private val sideLock = SideLock()
    private val signal: SignalProvider =
        SignalProvider.forProfile(profile, sideLock)

    private var currentPhase = RepPhase.IDLE
    private var repCount = 0
    private val calibration = CalibrationEvaluator(profile)
    private val smoother = LandmarkSmoother()
    private val cycle = RepCycle()
    private val hands = PlantedHands()

    /** 0..1 towards the stable hold, for the framing silhouette. */
    var calibrationProgress = 0.0
        private set
    private var lastConfidence = 0.0
    private var formBrokenThisRep = false
    private var brokenFormHint: String? = null
    private var pendingFormHint: String? = null

    /** When the current fault first appeared; it counts after the hold. */
    private var formFaultSinceMs: Long? = null

    /** The last frame that passed the tracking gate, for the grace window. */
    private var lastTrackedMs: Long? = null

    /** The cycle restarts from the first depth read after loss or calibration. */
    private var needsCycleReset = true

    val phase: RepPhase get() = currentPhase
    val reps: Int get() = repCount
    val lockedSide: BodySide? get() = sideLock.lockedSide

    private var currentDiagnostics = RepDiagnostics(RepPhase.IDLE)

    /**
     * The last frame's internals, for the Phase 5 tuning HUD.
     *
     * Recorded on every frame rather than behind a debug flag: an engine that
     * behaves differently when observed is an engine whose tuning does not
     * transfer to the build that ships. The payload drops these fields at the
     * channel boundary instead.
     */
    val diagnostics: RepDiagnostics get() = currentDiagnostics

    private fun landmarkConfidence(frame: PoseFrame): Map<Int, Double> =
        profile.requiredLandmarks.associateWith { frame[it].confidence }

    private fun record(
        frame: PoseFrame,
        tracking: Boolean,
        depth: Double? = null,
        depthGate: Boolean? = null,
        formGate: Boolean? = null,
        agreementGate: Boolean? = null,
    ) {
        currentDiagnostics = RepDiagnostics(
            phase = currentPhase,
            depth = depth,
            primaryAngle = signal.lastPrimaryAngle,
            gates = buildMap {
                put(Gate.TRACKING, tracking)
                depthGate?.let { put(Gate.DEPTH, it) }
                formGate?.let { put(Gate.FORM, it) }
                agreementGate?.let { put(Gate.AGREEMENT, it) }
            },
            signals = signal.lastSignals,
            displacement = signal.lastSignals["displacement"],
            lockedSide = sideLock.lockedSide?.name?.lowercase(),
            sideMargin = if (sideLock.isLocked) sideLock.margin else null,
            landmarkConfidence = landmarkConfidence(frame),
        )
    }

    /**
     * Records the timing gate on the frame just snapshotted. Separate because
     * timing is only knowable at the end of a rep, after [record] has run.
     */
    private fun setTiming(passed: Boolean) {
        currentDiagnostics = currentDiagnostics.copy(
            phase = currentPhase,
            gates = currentDiagnostics.gates + (Gate.TIMING to passed),
        )
    }

    fun begin() {
        currentPhase = RepPhase.CALIBRATING
        repCount = 0
        calibration.reset()
        smoother.reset()
        formBrokenThisRep = false
        formFaultSinceMs = null
        lastTrackedMs = null
        signal.reset()
    }

    fun abort() {
        currentPhase = RepPhase.ABORTED
    }

    fun recalibrate() {
        currentPhase = RepPhase.CALIBRATING
        calibration.reset()
        signal.reset()
    }

    fun process(raw: PoseFrame): RepEvent? {
        if (currentPhase == RepPhase.COMPLETE ||
            currentPhase == RepPhase.ABORTED
        ) {
            return null
        }

        val conf = TrackingGate.confidence(profile, raw, sideLock.lockedSide)
        lastConfidence = conf

        if (conf < profile.confidenceFloor) return untracked(raw, conf)
        // A scrambled limb at full confidence is losing sight of the athlete
        // too; refused before smoothing so the glitch never reaches the filter.
        if (!JointPlausibility.ok(profile, raw)) return untracked(raw, conf)

        lastTrackedMs = raw.timestampMs
        hands.observe(raw)
        val frame = smoother.smooth(raw)

        return when (currentPhase) {
            RepPhase.CALIBRATING -> {
                record(frame, tracking = true)
                calibrate(frame)
            }
            RepPhase.READY, RepPhase.UP, RepPhase.DOWN -> count(frame)
            else -> null
        }
    }

    /** A frame the tracking gate refused. */
    private fun untracked(frame: PoseFrame, conf: Double): RepEvent {
        // A dropout of a frame or two is the pose model blinking. Ride through
        // it: nothing is cancelled and nothing is counted.
        val last = lastTrackedMs
        if (last != null &&
            frame.timestampMs - last <= ExerciseProfile.TRACKING_LOSS_GRACE_MS
        ) {
            record(frame, tracking = false)
            return emit()
        }

        calibration.reset()
        smoother.reset()
        formFaultSinceMs = null
        // Longer than that invalidates the rep: we cannot know whether depth
        // was reached, and guessing in the athlete's favour is a false rep.
        if (!profile.holdsDownThroughLoss) {
            if (currentPhase == RepPhase.DOWN) currentPhase = RepPhase.READY
            needsCycleReset = true
        }
        record(frame, tracking = false)
        return emit(
            hint = if (conf <= ExerciseProfile.NO_PERSON_CONFIDENCE_CEILING) {
                Hint.NO_PERSON
            } else {
                Hint.OUT_OF_FRAME
            },
        )
    }

    private fun calibrate(frame: PoseFrame): RepEvent {
        signal.observe(frame)

        val status = calibration.evaluate(frame)
        calibrationProgress = status.holdProgress

        if (!status.ready) return emit(hint = status.hint)

        signal.calibrate(frame)
        currentPhase = RepPhase.READY
        // Rest is the pose they just held still in, not whatever the next frame
        // reads. A frame arriving mid-descent would otherwise anchor "rest" at
        // the bottom of a rep, and nothing would ever count.
        cycle.reset(signal.read(frame).depth ?: 0.0, frame.timestampMs)
        needsCycleReset = false
        return emit()
    }

    private fun depthOf(frame: PoseFrame): Double? {
        val reading = signal.read(frame)

        // A signal-level complaint outranks a form note.
        val fault = reading.hint
            ?: FormValidator.check(profile, frame, sideLock.lockedSide).hint

        if (fault == null) {
            formFaultSinceMs = null
            pendingFormHint = null
        } else {
            val since = formFaultSinceMs ?: frame.timestampMs
            formFaultSinceMs = since
            pendingFormHint =
                if (frame.timestampMs - since >= ExerciseProfile.FORM_FAULT_HOLD_MS) {
                    fault
                } else {
                    null
                }
        }
        return reading.depth
    }

    private fun count(frame: PoseFrame): RepEvent {
        val depth = depthOf(frame)
        val now = frame.timestampMs
        val fault = pendingFormHint

        record(
            frame,
            tracking = true,
            depth = depth,
            depthGate = depth != null &&
                depth >= ExerciseProfile.CYCLE_MIN_PEAK_DEPTH,
            formGate = fault == null,
            agreementGate = fault != Hint.SIGNALS_DISAGREE,
        )

        if (depth == null) return emit(hint = fault)

        if (needsCycleReset) {
            needsCycleReset = false
            cycle.reset(depth, now)
        }

        val event = cycle.update(depth, now)
        // Disagreeing signals are advice, not a form fault: the depth they
        // produce is already the cautious one.
        val voids = fault != null && fault in Hint.REP_VOIDING
        if (cycle.descending && voids) {
            formBrokenThisRep = true
            brokenFormHint = fault
        }

        return when (event) {
            CycleEvent.DESCENDED -> {
                // From the start of the descent: getting into position never
                // counts against the first rep.
                hands.reset()
                currentPhase = RepPhase.DOWN
                formBrokenThisRep = voids
                brokenFormHint = fault
                emit()
            }

            // Back at the top after a descent that never reached depth. Say
            // so: silence here is what makes a counter feel broken.
            CycleEvent.SHALLOW -> {
                currentPhase = RepPhase.READY
                emit(hint = profile.partialRepHint)
            }

            CycleEvent.COMPLETED -> finishRep(now)

            CycleEvent.NONE ->
                if (cycle.descending && now - cycle.startMs > profile.maxRepMs) {
                    // Stuck at depth for longer than any rep lasts: stalled or
                    // a wrong baseline. Either way this pose is the new rest.
                    currentPhase = RepPhase.READY
                    signal.rebaseline(frame)
                    needsCycleReset = true
                    setTiming(false)
                    emit(hint = Hint.TOO_SLOW)
                } else {
                    emit(hint = fault)
                }
        }
    }

    private fun finishRep(now: Long): RepEvent {
        val elapsed = now - cycle.startMs
        currentPhase = RepPhase.UP
        val formBroken = formBrokenThisRep
        formBrokenThisRep = false

        if (elapsed < profile.minRepMs) {
            setTiming(false)
            return emit(hint = Hint.TOO_FAST)
        }
        setTiming(true)
        if (formBroken) return emit(hint = brokenFormHint)

        // The elbow bent, but were the hands planted? Moving only the hands
        // bends the elbow as much as a pushup does.
        val travel = hands.travel
        if (profile.requiresPlantedHands && travel != null &&
            travel > ExerciseProfile.PUSHUP_MAX_HAND_TRAVEL
        ) {
            return emit(hint = Hint.NOT_DEEP_ENOUGH)
        }

        repCount++
        if (repCount >= repTarget) currentPhase = RepPhase.COMPLETE
        return emit(repCounted = true)
    }

    private fun emit(hint: String? = null, repCounted: Boolean = false) =
        RepEvent(
            phase = currentPhase,
            reps = repCount,
            remaining = (repTarget - repCount).coerceIn(0, repTarget),
            confidence = lastConfidence,
            hint = hint,
            repCounted = repCounted,
        )

}
