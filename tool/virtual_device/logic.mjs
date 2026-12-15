// 虚拟设备上那些 matter.js 只留了空实现的命令。
//
// 空实现不会进入 AcceptedCommandList。界面照样把按钮放出来，设备就回
// unsupported command。这里按规范把状态改掉，命令才真正可用。

import {
    ChimeServer,
    ClosureControlServer,
    ClosureDimensionServer,
    EnergyEvseServer,
    MicrowaveOvenControlServer,
    OperationalStateServer,
    RvcOperationalStateServer,
    SmokeCoAlarmServer,
    TemperatureControlServer,
    ValveConfigurationAndControlServer,
} from '@matter/main/behaviors';
import { ClosureControl } from '@matter/types/clusters/closure-control';
import { ClosureDimension } from '@matter/types/clusters/closure-dimension';
import { EnergyEvse } from '@matter/types/clusters/energy-evse';
import { OperationalState } from '@matter/types/clusters/operational-state';
import { RvcOperationalState } from '@matter/types/clusters/rvc-operational-state';
import { SmokeCoAlarm } from '@matter/types/clusters/smoke-co-alarm';
import { ValveConfigurationAndControl } from '@matter/types/clusters/valve-configuration-and-control';

const noError = {
    commandResponseState: { errorStateId: OperationalState.ErrorState.NoError },
};
const invalidInState = {
    commandResponseState: { errorStateId: OperationalState.ErrorState.CommandInvalidInState },
};

function snapPercent(position, resolution) {
    const step = resolution > 0 ? resolution : 1;
    const snapped = Math.round(position / step) * step;
    if (snapped < 0) return 0;
    if (snapped > 10000) return 10000;
    return snapped;
}

export class VirtualClosureDimensionServer extends ClosureDimensionServer.with(
    'Positioning',
    'Unit',
    'Translation',
) {
    setTarget({ position } = {}) {
        if (position == null) return;
        const next = snapPercent(position, this.state.resolution);
        this.state.targetState = { position: next };
        this.state.currentState = { position: next };
    }

    step({ direction, numberOfSteps = 1 } = {}) {
        const current = this.state.currentState?.position ?? 0;
        const delta = (this.state.stepValue || 100) * numberOfSteps;
        const target =
            direction === ClosureDimension.StepDirection.Decrease ? current - delta : current + delta;
        this.setTarget({ position: target });
    }
}

export class VirtualClosureControlServer extends ClosureControlServer.with('Positioning') {
    stop() {
        this.state.mainState = ClosureControl.MainState.Stopped;
    }

    moveTo({ position } = {}) {
        if (position === ClosureControl.TargetPosition.MoveToFullyClosed) {
            this.#place(ClosureControl.CurrentPosition.FullyClosed, true);
        } else if (position === ClosureControl.TargetPosition.MoveToFullyOpen) {
            this.#place(ClosureControl.CurrentPosition.FullyOpened, false);
        }
        this.stop();
    }

    #place(position, secure) {
        this.state.overallTargetState = { position };
        this.state.overallCurrentState = { position, secureState: secure };
    }
}

export class VirtualValveServer extends ValveConfigurationAndControlServer {
    open({ targetLevel } = {}) {
        this.state.targetState = ValveConfigurationAndControl.ValveState.Open;
        this.state.currentState = ValveConfigurationAndControl.ValveState.Open;
        if (this.features.level && targetLevel != null) {
            this.state.targetLevel = targetLevel;
            this.state.currentLevel = targetLevel;
        }
    }

    close() {
        this.state.targetState = ValveConfigurationAndControl.ValveState.Closed;
        this.state.currentState = ValveConfigurationAndControl.ValveState.Closed;
        if (this.features.level) this.state.currentLevel = 0;
    }
}

export class VirtualOperationalStateServer extends OperationalStateServer {
    start() {
        const state = this.state.operationalState;
        if (
            state !== OperationalState.OperationalStateEnum.Stopped &&
            state !== OperationalState.OperationalStateEnum.Error
        ) {
            return invalidInState;
        }
        this.state.operationalState = OperationalState.OperationalStateEnum.Running;
        return noError;
    }

    pause() {
        if (this.state.operationalState !== OperationalState.OperationalStateEnum.Running) {
            return this.state.operationalState === OperationalState.OperationalStateEnum.Paused
                ? noError
                : invalidInState;
        }
        this.state.operationalState = OperationalState.OperationalStateEnum.Paused;
        return noError;
    }

    resume() {
        if (this.state.operationalState !== OperationalState.OperationalStateEnum.Paused) {
            return this.state.operationalState === OperationalState.OperationalStateEnum.Running
                ? noError
                : invalidInState;
        }
        this.state.operationalState = OperationalState.OperationalStateEnum.Running;
        return noError;
    }

    stop() {
        const state = this.state.operationalState;
        if (
            state !== OperationalState.OperationalStateEnum.Running &&
            state !== OperationalState.OperationalStateEnum.Paused
        ) {
            return state === OperationalState.OperationalStateEnum.Stopped ? noError : invalidInState;
        }
        this.state.operationalState = OperationalState.OperationalStateEnum.Stopped;
        return noError;
    }
}

export class VirtualRvcOperationalStateServer extends RvcOperationalStateServer {
    #resumeTo = RvcOperationalState.OperationalState.Running;

    pause() {
        const state = this.state.operationalState;
        if (
            state !== RvcOperationalState.OperationalState.Running &&
            state !== RvcOperationalState.OperationalState.SeekingCharger
        ) {
            return state === RvcOperationalState.OperationalState.Paused ? noError : invalidInState;
        }
        this.#resumeTo = state;
        this.state.operationalState = RvcOperationalState.OperationalState.Paused;
        return noError;
    }

    resume() {
        if (this.state.operationalState !== RvcOperationalState.OperationalState.Paused) {
            return invalidInState;
        }
        this.state.operationalState = this.#resumeTo;
        return noError;
    }

    goHome() {
        const state = this.state.operationalState;
        if (
            state === RvcOperationalState.OperationalState.Charging ||
            state === RvcOperationalState.OperationalState.Docked
        ) {
            return invalidInState;
        }
        // 虚拟设备没有行程，回充直接停在基站上。
        this.state.operationalState = RvcOperationalState.OperationalState.Docked;
        return noError;
    }
}

export class VirtualSmokeCoAlarmServer extends SmokeCoAlarmServer.with('SmokeAlarm', 'CoAlarm') {
    selfTestRequest() {
        const previous = this.state.expressedState;
        this.state.testInProgress = true;
        this.state.expressedState = SmokeCoAlarm.ExpressedState.Testing;
        const endpoint = this.endpoint;
        const timer = setTimeout(() => {
            endpoint
                .set({
                    smokeCoAlarm: {
                        testInProgress: false,
                        expressedState: previous ?? SmokeCoAlarm.ExpressedState.Normal,
                    },
                })
                .catch(() => {});
        }, 2000);
        timer.unref();
    }
}

export class VirtualTemperatureControlServer extends TemperatureControlServer.with('TemperatureNumber') {
    setTemperature({ targetTemperature } = {}) {
        if (targetTemperature == null) return;
        let value = targetTemperature;
        const { minTemperature, maxTemperature } = this.state;
        if (typeof minTemperature === 'number' && value < minTemperature) value = minTemperature;
        if (typeof maxTemperature === 'number' && value > maxTemperature) value = maxTemperature;
        this.state.temperatureSetpoint = value;
    }
}

export class VirtualMicrowaveServer extends MicrowaveOvenControlServer.with('PowerAsNumber') {
    setCookingParameters({ cookTime, powerSetting, startAfterSetting } = {}) {
        if (cookTime != null) {
            const max = this.state.maxCookTime ?? cookTime;
            this.state.cookTime = Math.max(0, Math.min(max, cookTime));
        }
        if (powerSetting != null) {
            const min = this.state.minPower ?? powerSetting;
            const max = this.state.maxPower ?? powerSetting;
            this.state.powerSetting = Math.max(min, Math.min(max, powerSetting));
        }
        if (startAfterSetting && (this.state.cookTime ?? 0) > 0) {
            const operational = this.agent.maybeGet(OperationalStateServer);
            if (
                operational &&
                (operational.state.operationalState === OperationalState.OperationalStateEnum.Stopped ||
                    operational.state.operationalState === OperationalState.OperationalStateEnum.Paused)
            ) {
                operational.state.operationalState = OperationalState.OperationalStateEnum.Running;
            }
        }
    }
}

export class VirtualChimeServer extends ChimeServer {
    playChimeSound({ chimeId } = {}) {
        if (this.state.enabled === false) return;
        if (chimeId == null) return;
        const sounds = this.state.installedChimeSounds ?? [];
        const known = sounds.some(sound => sound.chimeId === chimeId);
        if (sounds.length > 0 && !known) return;
        this.state.selectedChime = chimeId;
    }
}

export class VirtualEnergyEvseServer extends EnergyEvseServer {
    enableCharging({ chargingEnabledUntil = null, minimumChargeCurrent, maximumChargeCurrent } = {}) {
        this.state.chargingEnabledUntil = chargingEnabledUntil;
        if (minimumChargeCurrent != null) this.state.minimumChargeCurrent = minimumChargeCurrent;
        if (maximumChargeCurrent != null) this.state.maximumChargeCurrent = maximumChargeCurrent;
        this.state.supplyState = EnergyEvse.SupplyState.ChargingEnabled;
    }

    disable() {
        this.state.supplyState = EnergyEvse.SupplyState.Disabled;
        this.state.chargingEnabledUntil = null;
    }
}
