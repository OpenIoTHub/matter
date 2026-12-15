// 虚拟设备补上的命令：接受列表里要有，调用之后状态要变。
import assert from 'node:assert/strict';
import dgram from 'node:dgram';
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';

import { Endpoint, Environment, ServerNode, VendorId } from '@matter/main';
import { BridgedDeviceBasicInformationServer } from '@matter/main/behaviors';
import {
    ChimeDevice,
    ClosureDevice,
    ClosurePanelDevice,
    DishwasherDevice,
    EnergyEvseDevice,
    MicrowaveOvenDevice,
    RoboticVacuumCleanerDevice,
    SmokeCoAlarmDevice,
    TemperatureControlledCabinetDevice,
    WaterValveDevice,
} from '@matter/main/devices';
import { AggregatorEndpoint } from '@matter/main/endpoints';

import {
    VirtualChimeServer,
    VirtualClosureControlServer,
    VirtualClosureDimensionServer,
    VirtualEnergyEvseServer,
    VirtualMicrowaveServer,
    VirtualOperationalStateServer,
    VirtualRvcOperationalStateServer,
    VirtualSmokeCoAlarmServer,
    VirtualTemperatureControlServer,
    VirtualValveServer,
} from './logic.mjs';

function freeUdpPort() {
    return new Promise((resolve, reject) => {
        const socket = dgram.createSocket('udp4');
        socket.once('error', reject);
        socket.bind(0, () => {
            const { port } = socket.address();
            socket.close(() => resolve(port));
        });
    });
}

function includes(list, ...ids) {
    for (const id of ids) assert.ok(list.includes(id), `accepted ${list} missing ${id}`);
}

test('虚拟设备接受界面发出的命令并改状态', async () => {
    const storage = await mkdtemp(join(tmpdir(), 'oih-matter-logic-'));
    const environment = Environment.default;
    environment.vars.set('storage.path', storage);
    environment.vars.set('log.level', 'error');
    const port = await freeUdpPort();
    const node = await ServerNode.create({
        id: `logic-${port}`,
        network: { port },
        commissioning: { passcode: 20202021, discriminator: 3840 },
        productDescription: { name: 'logic', deviceType: AggregatorEndpoint.deviceType },
        basicInformation: {
            vendorName: 'OpenIoTHub',
            vendorId: VendorId(0xfff1),
            nodeLabel: 'logic',
            productName: 'logic',
            productId: 0x8000,
            serialNumber: `logic-${port}`,
            uniqueId: `logic-${port}`,
        },
    });
    try {
        const aggregator = new Endpoint(AggregatorEndpoint, { id: 'aggregator' });
        await node.add(aggregator);
        const stopped = {
            phaseList: [],
            currentPhase: null,
            operationalStateList: [
                { operationalStateId: 0 },
                { operationalStateId: 1 },
                { operationalStateId: 2 },
                { operationalStateId: 3 },
            ],
            operationalState: 0,
            operationalError: { errorStateId: 0 },
        };
        const add = (type, id, state) =>
            aggregator.add(
                new Endpoint(type.with(BridgedDeviceBasicInformationServer), {
                    id,
                    bridgedDeviceBasicInformation: {
                        nodeLabel: id,
                        productName: id,
                        productLabel: id,
                        serialNumber: id,
                        reachable: true,
                    },
                    ...state,
                }),
            );
        const panel = await add(
            ClosurePanelDevice.with(VirtualClosureDimensionServer),
            'panel',
            {
                descriptor: { tagList: [{ mfgCode: null, namespaceId: 69, tag: 0 }] },
                closureDimension: {
                    currentState: { position: 0 },
                    targetState: { position: 0 },
                    resolution: 100,
                    stepValue: 100,
                    unit: 0,
                    unitRange: { min: 0, max: 2000 },
                    translationDirection: 1,
                },
            },
        );
        const gate = await add(ClosureDevice.with(VirtualClosureControlServer), 'gate', {
            descriptor: { tagList: [{ mfgCode: null, namespaceId: 1, tag: 0 }] },
            closureControl: {
                mainState: 0,
                currentErrorList: [],
                overallCurrentState: { position: 0, secureState: true },
                overallTargetState: { position: 0 },
            },
        });
        const valve = await add(WaterValveDevice.with(VirtualValveServer), 'valve', {
            valveConfigurationAndControl: {
                currentState: 0,
                targetState: 0,
                openDuration: null,
                defaultOpenDuration: null,
                remainingDuration: null,
            },
        });
        const washer = await add(DishwasherDevice.with(VirtualOperationalStateServer), 'washer', {
            operationalState: stopped,
        });
        const vacuum = await add(
            RoboticVacuumCleanerDevice.with(VirtualRvcOperationalStateServer),
            'vacuum',
            {
                rvcRunMode: {
                    supportedModes: [
                        { label: 'Idle', mode: 0, modeTags: [{ value: 16384 }] },
                        { label: 'Cleaning', mode: 1, modeTags: [{ value: 16385 }] },
                    ],
                    currentMode: 0,
                },
                rvcOperationalState: {
                    ...stopped,
                    operationalStateList: [
                        ...stopped.operationalStateList,
                        { operationalStateId: 64 },
                        { operationalStateId: 65 },
                        { operationalStateId: 66 },
                    ],
                },
            },
        );
        const alarm = await add(SmokeCoAlarmDevice.with(VirtualSmokeCoAlarmServer), 'alarm', {
            smokeCoAlarm: {
                expressedState: 0,
                smokeState: 0,
                coState: 0,
                batteryAlert: 0,
                testInProgress: false,
                hardwareFaultAlert: false,
                endOfServiceAlert: 0,
            },
        });
        const fridge = await add(
            TemperatureControlledCabinetDevice.with(VirtualTemperatureControlServer),
            'fridge',
            { temperatureControl: { temperatureSetpoint: 400, minTemperature: 200, maxTemperature: 800 } },
        );
        const microwave = await add(MicrowaveOvenDevice.with(VirtualMicrowaveServer), 'microwave', {
            operationalState: stopped,
            microwaveOvenMode: {
                supportedModes: [
                    { label: 'Normal', mode: 0, modeTags: [{ value: 16384 }] },
                    { label: 'Defrost', mode: 1, modeTags: [{ value: 16385 }] },
                ],
                currentMode: 0,
            },
            microwaveOvenControl: { cookTime: 60, maxCookTime: 600, powerSetting: 10, minPower: 1, maxPower: 10 },
        });
        const chime = await add(ChimeDevice.with(VirtualChimeServer), 'chime', {
            chime: {
                installedChimeSounds: [{ chimeId: 0, name: 'Ding' }],
                selectedChime: 0,
                enabled: true,
            },
        });
        const evse = await add(EnergyEvseDevice.with(VirtualEnergyEvseServer), 'evse', {
            energyEvseMode: {
                supportedModes: [
                    { label: 'Manual', mode: 0, modeTags: [{ value: 16384 }] },
                    { label: 'V2X', mode: 1, modeTags: [{ value: 16387 }] },
                ],
                currentMode: 0,
            },
            energyEvse: {
                state: 0,
                supplyState: 0,
                faultState: 0,
                chargingEnabledUntil: null,
                circuitCapacity: 32000,
                minimumChargeCurrent: 6000,
                maximumChargeCurrent: 32000,
                sessionId: null,
                sessionDuration: 0,
                sessionEnergyCharged: 0,
            },
        });
        await node.start();

        includes(panel.state.closureDimension.acceptedCommandList, 0, 1);
        await panel.commands.closureDimension.step({ direction: 1, numberOfSteps: 1 });
        assert.equal(panel.state.closureDimension.currentState.position, 100);
        await panel.commands.closureDimension.setTarget({ position: 5050 });
        assert.equal(panel.state.closureDimension.currentState.position, 5100);

        includes(gate.state.closureControl.acceptedCommandList, 0, 1);
        await gate.commands.closureControl.moveTo({ position: 1 });
        assert.equal(gate.state.closureControl.overallCurrentState.position, 1);
        assert.equal(gate.state.closureControl.mainState, 0);
        await gate.commands.closureControl.moveTo({ position: 0 });
        assert.equal(gate.state.closureControl.overallCurrentState.position, 0);
        await gate.commands.closureControl.stop();
        assert.equal(gate.state.closureControl.mainState, 0);

        includes(valve.state.valveConfigurationAndControl.acceptedCommandList, 0, 1);
        await valve.commands.valveConfigurationAndControl.open({});
        assert.equal(valve.state.valveConfigurationAndControl.currentState, 1);
        await valve.commands.valveConfigurationAndControl.close();
        assert.equal(valve.state.valveConfigurationAndControl.currentState, 0);

        includes(washer.state.operationalState.acceptedCommandList, 0, 1, 2, 3);
        await washer.commands.operationalState.start();
        assert.equal(washer.state.operationalState.operationalState, 1);
        await washer.commands.operationalState.pause();
        assert.equal(washer.state.operationalState.operationalState, 2);
        await washer.commands.operationalState.resume();
        assert.equal(washer.state.operationalState.operationalState, 1);
        await washer.commands.operationalState.stop();
        assert.equal(washer.state.operationalState.operationalState, 0);

        includes(vacuum.state.rvcOperationalState.acceptedCommandList, 0, 3, 128);
        await vacuum.commands.rvcOperationalState.goHome();
        assert.equal(vacuum.state.rvcOperationalState.operationalState, 66);

        includes(alarm.state.smokeCoAlarm.acceptedCommandList, 0);
        await alarm.commands.smokeCoAlarm.selfTestRequest();
        assert.equal(alarm.state.smokeCoAlarm.expressedState, 4);

        includes(fridge.state.temperatureControl.acceptedCommandList, 0);
        await fridge.commands.temperatureControl.setTemperature({ targetTemperature: 500 });
        assert.equal(fridge.state.temperatureControl.temperatureSetpoint, 500);

        includes(microwave.state.microwaveOvenControl.acceptedCommandList, 0);
        await microwave.commands.microwaveOvenControl.setCookingParameters({
            cookTime: 90,
            powerSetting: 8,
            startAfterSetting: true,
        });
        assert.equal(microwave.state.microwaveOvenControl.cookTime, 90);
        assert.equal(microwave.state.microwaveOvenControl.powerSetting, 8);
        assert.equal(microwave.state.operationalState.operationalState, 1);

        includes(chime.state.chime.acceptedCommandList, 0);
        await chime.commands.chime.playChimeSound({ chimeId: 0 });
        assert.equal(chime.state.chime.selectedChime, 0);

        includes(evse.state.energyEvse.acceptedCommandList, 1, 2);
        await evse.commands.energyEvse.enableCharging({
            chargingEnabledUntil: null,
            minimumChargeCurrent: 6000,
            maximumChargeCurrent: 32000,
        });
        assert.equal(evse.state.energyEvse.supplyState, 1);
        await evse.commands.energyEvse.disable();
        assert.equal(evse.state.energyEvse.supplyState, 0);
    } finally {
        await node.close();
        await rm(storage, { recursive: true, force: true });
    }
});
