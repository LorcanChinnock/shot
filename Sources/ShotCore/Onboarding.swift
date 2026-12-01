public enum OnboardingStep: Sendable {
    case permission
    case accessibility
    case setup
    case tryIt
}

public enum OnboardingProgress: String, Sendable {
    case new
    case done

    public init(saved: String?, hasSavedSettings: Bool) {
        self = saved.flatMap(Self.init(rawValue:)) ?? (hasSavedSettings ? .done : .new)
    }

    public func steps(hasPermission: Bool, hasAccessibility: Bool) -> [OnboardingStep] {
        switch self {
        case .new: (hasPermission ? [] : [.permission]) + [.setup, .tryIt]
        case .done: hasPermission ? [] : [.permission]
        }
    }

    public static func replaySteps(hasPermission: Bool, hasAccessibility: Bool) -> [OnboardingStep] {
        access(hasPermission: hasPermission, hasAccessibility: hasAccessibility) + [.setup, .tryIt]
    }

    private static func access(hasPermission: Bool, hasAccessibility: Bool) -> [OnboardingStep] {
        (hasPermission ? [] : [.permission]) + (hasAccessibility ? [] : [.accessibility])
    }
}

public struct OnboardingIndicatorItem: Equatable, Sendable {
    public enum State: Sendable {
        case done, current, upcoming
    }

    public let step: OnboardingStep
    public let state: State

    public init(step: OnboardingStep, state: State) {
        self.step = step
        self.state = state
    }

    public static func items(steps: [OnboardingStep], current: Int, finished: Bool) -> [OnboardingIndicatorItem] {
        let granted = !steps.contains(.permission)
        let all = (granted ? [.permission] : []) + steps
        guard all.count > 1 else {
            return []
        }
        let showing = current + (granted ? 1 : 0)
        return all.enumerated().map { index, step in
            let state: State = index < showing || (index == showing && finished) ? .done : index == showing ? .current : .upcoming
            return OnboardingIndicatorItem(step: step, state: state)
        }
    }
}
