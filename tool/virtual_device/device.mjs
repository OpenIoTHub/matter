#!/usr/bin/env node
// 虚拟 Matter 设备（matter.js）：Matter 端到端测试的对端。
//
// 一个桥接节点下挂几种常见设备，覆盖应用内置的设备类型控件：
//   开关灯、调光灯、彩灯、插座、温度、湿度、门磁、人体、
//   门锁、窗帘、恒温器、风扇、空气质量、烟感、漏水、流量、扫地机器人、
//   水阀、水泵、温控柜、洗碗机、微波炉、音箱、门铃、雨感、土壤湿度、
//   模式选择、电表、充电桩、大门、帘片、电价、供电表计、计量点
//
// 配置走环境变量（matter.js 自己会解析命令行参数，不和它抢）：
//   OIH_MATTER_PORT=5540  OIH_MATTER_PASSCODE=20202021  OIH_MATTER_DISCRIMINATOR=3840
//   指定端口已被占用时自动改用另一个空闲 UDP 端口（IPv4 和 IPv6 都要能绑上）。
//   OIH_MATTER_STORAGE=<目录>  OIH_MATTER_NAME=<名字>  OIH_MATTER_SINGLE=onoff  OIH_MATTER_LOG=notice
//   OIH_MATTER_EXIT_ON_EOF=1  标准输入关闭时退出（测试用：测试进程没了，设备跟着退出）
// 启动后在标准输出打印一行 `READY {json}`（配对码等），之后每次属性被改动打印 `EVENT {json}`。

import { createSocket } from 'node:dgram';
import { Endpoint, Environment, ServerNode, VendorId } from '@matter/main';
import {
    BridgedDeviceBasicInformationServer,
    CommodityPriceServer,
    ElectricalEnergyMeasurementServer,
    ElectricalPowerMeasurementServer,
    FanControlServer,
    OccupancySensingServer,
    PumpConfigurationAndControlServer,
    ThermostatServer,
    WindowCoveringServer,
} from '@matter/main/behaviors';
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
import {
    AirQualitySensorDevice,
    ChimeDevice,
    ClosureDevice,
    ClosurePanelDevice,
    ContactSensorDevice,
    DishwasherDevice,
    DimmableLightDevice,
    ElectricalEnergyTariffDevice,
    ElectricalMeterDevice,
    ElectricalUtilityMeterDevice,
    EnergyEvseDevice,
    DoorLockDevice,
    ExtendedColorLightDevice,
    FanDevice,
    FlowSensorDevice,
    HumiditySensorDevice,
    MeterReferencePointDevice,
    ModeSelectDevice,
    MicrowaveOvenDevice,
    OccupancySensorDevice,
    PumpDevice,
    RainSensorDevice,
    OnOffLightDevice,
    OnOffPlugInUnitDevice,
    RoboticVacuumCleanerDevice,
    SmokeCoAlarmDevice,
    SoilSensorDevice,
    SpeakerDevice,
    TemperatureControlledCabinetDevice,
    TemperatureSensorDevice,
    ThermostatDevice,
    WaterLeakDetectorDevice,
    WaterValveDevice,
    WindowCoveringDevice,
} from '@matter/main/devices';
import { AggregatorEndpoint } from '@matter/main/endpoints';

function arg(name, fallback) {
    const value = process.env[`OIH_MATTER_${name.toUpperCase().replace(/-/g, '_')}`];
    return value === undefined || value === '' ? fallback : value;
}

// matter.js 会在 IPv4 和 IPv6 上绑同一个端口。5540 常被本机别的 Matter 进程占着，
// 只检查其中一种地址族会在另一种上启动失败。
function udpPortAvailable(port, family) {
    const socket = createSocket(family);
    return new Promise(resolve => {
        let settled = false;
        const finish = available => {
            if (settled) return;
            settled = true;
            try {
                socket.close(() => resolve(available));
            } catch {
                resolve(available);
            }
        };
        socket.once('error', error => {
            if (family === 'udp6' && (error?.code === 'EAFNOSUPPORT' || error?.code === 'EADDRNOTAVAIL')) {
                finish(true);
                return;
            }
            finish(false);
        });
        socket.bind(port, () => finish(true));
    });
}

async function choosePort(requested) {
    const free = async candidate =>
        candidate > 0 &&
        candidate < 65536 &&
        (await udpPortAvailable(candidate, 'udp4')) &&
        (await udpPortAvailable(candidate, 'udp6'));
    if (await free(requested)) return requested;
    if (requested) {
        console.error(
            `Matter virtual device: UDP ${requested} is already in use; binding a free port instead`,
        );
    }
    for (let attempt = 0; attempt < 8; attempt++) {
        const probe = createSocket('udp4');
        const candidate = await new Promise((resolve, reject) => {
            probe.once('error', reject);
            probe.bind(0, () => resolve(probe.address().port));
        });
        await new Promise(resolve => probe.close(resolve));
        if (await free(candidate)) return candidate;
    }
    throw new Error('could not find a free UDP port for the virtual Matter device');
}

const port = await choosePort(Number(arg('port', '5540')));
const passcode = Number(arg('passcode', '20202021'));
const discriminator = Number(arg('discriminator', '3840'));
const name = arg('name', 'OIH Test Bridge');
const single = arg('single', '');
const storage = arg('storage', '');
const uniqueId = arg('unique-id', `oih-test-${port}`);

const environment = Environment.default;
if (storage) {
    environment.vars.set('storage.path', storage);
}
environment.vars.set('log.level', arg('log', 'notice'));

const emit = (kind, data) => process.stdout.write(`${kind} ${JSON.stringify(data)}\n`);

const node = await ServerNode.create({
    id: uniqueId,
    network: { port },
    commissioning: { passcode, discriminator },
    productDescription: { name, deviceType: single ? OnOffLightDevice.deviceType : AggregatorEndpoint.deviceType },
    basicInformation: {
        vendorName: 'OpenIoTHub',
        vendorId: VendorId(0xfff1),
        nodeLabel: name,
        productName: name,
        productLabel: name,
        productId: 0x8000,
        serialNumber: uniqueId,
        uniqueId,
    },
});

// 每个属性有一个 `<属性名>$Changed` 事件；它们不可枚举，所以按状态里的属性名逐个取。
function watch(endpoint, label) {
    for (const cluster of Object.keys(endpoint.state)) {
        const events = endpoint.events[cluster];
        if (!events) continue;
        for (const attribute of Object.keys(endpoint.state[cluster] ?? {})) {
            const event = events[`${attribute}$Changed`];
            if (typeof event?.on !== 'function') continue;
            event.on(value => {
                emit('EVENT', { endpoint: label, cluster, attribute, value: plain(value) });
            });
        }
    }
}

function plain(value) {
    return JSON.parse(JSON.stringify(value, (_k, v) => (typeof v === 'bigint' ? v.toString() : v)) ?? 'null');
}

const endpoints = {};

if (single === 'onoff') {
    endpoints.light = new Endpoint(OnOffLightDevice, { id: 'light' });
    await node.add(endpoints.light);
} else {
    const aggregator = new Endpoint(AggregatorEndpoint, { id: 'aggregator' });
    await node.add(aggregator);
    const bridged = (type, id, label, state = {}) => {
        const endpoint = new Endpoint(type.with(BridgedDeviceBasicInformationServer), {
            id,
            bridgedDeviceBasicInformation: {
                nodeLabel: label,
                productName: label,
                productLabel: label,
                serialNumber: `${uniqueId}-${id}`,
                reachable: true,
            },
            ...state,
        });
        endpoints[id] = endpoint;
        return endpoint;
    };
    await aggregator.add(bridged(OnOffLightDevice, 'light', 'Ceiling Light'));
    await aggregator.add(bridged(DimmableLightDevice, 'dimmer', 'Desk Lamp'));
    await aggregator.add(
        bridged(ExtendedColorLightDevice, 'color', 'Color Strip', {
            colorControl: {
                colorMode: 0,
                enhancedColorMode: 0,
                colorTempPhysicalMinMireds: 153,
                colorTempPhysicalMaxMireds: 500,
                coupleColorTempToLevelMinMireds: 153,
                startUpColorTemperatureMireds: null,
            },
        }),
    );
    await aggregator.add(bridged(OnOffPlugInUnitDevice, 'plug', 'Coffee Plug'));
    await aggregator.add(
        bridged(TemperatureSensorDevice, 'temperature', 'Room Temperature', {
            temperatureMeasurement: { measuredValue: 2150, minMeasuredValue: -4000, maxMeasuredValue: 8500 },
        }),
    );
    await aggregator.add(
        bridged(HumiditySensorDevice, 'humidity', 'Room Humidity', {
            relativeHumidityMeasurement: { measuredValue: 4520, minMeasuredValue: 0, maxMeasuredValue: 10000 },
        }),
    );
    await aggregator.add(
        bridged(ContactSensorDevice, 'contact', 'Front Door', { booleanState: { stateValue: true } }),
    );
    await aggregator.add(
        bridged(OccupancySensorDevice.with(OccupancySensingServer.with('PassiveInfrared')), 'occupancy', 'Hallway Motion', {
            occupancySensing: {
                occupancy: { occupied: false },
                occupancySensorType: 0,
                occupancySensorTypeBitmap: { pir: true, ultrasonic: false, physicalContact: false },
            },
        }),
    );
    await aggregator.add(
        bridged(DoorLockDevice, 'lock', 'Front Lock', {
            doorLock: {
                lockState: 2,
                lockType: 0,
                actuatorEnabled: true,
                operatingMode: 0,
                // 这个位图是反的：某一位置 1 表示不支持该模式
                supportedOperatingModes: { normal: false },
            },
        }),
    );
    await aggregator.add(
        bridged(
            WindowCoveringDevice.with(WindowCoveringServer.with('Lift', 'PositionAwareLift')),
            'shade',
            'Living Shade',
            {
                windowCovering: {
                    currentPositionLiftPercent100ths: 0,
                    currentPositionLiftPercentage: 0,
                    configStatus: { operational: true, liftPositionAware: true },
                },
            },
        ),
    );
    await aggregator.add(
        bridged(
            ThermostatDevice.with(ThermostatServer.with('Heating', 'Cooling', 'AutoMode')),
            'thermostat',
            'Hall Thermostat',
            {
                thermostat: {
                    localTemperature: 2150,
                    occupiedHeatingSetpoint: 2000,
                    occupiedCoolingSetpoint: 2600,
                    systemMode: 4,
                    controlSequenceOfOperation: 4,
                    minHeatSetpointLimit: 700,
                    maxHeatSetpointLimit: 3000,
                    minCoolSetpointLimit: 1600,
                    maxCoolSetpointLimit: 3200,
                },
            },
        ),
    );
    await aggregator.add(
        bridged(FanDevice.with(FanControlServer.with('MultiSpeed')), 'fan', 'Ceiling Fan', {
            fanControl: {
                fanMode: 0,
                fanModeSequence: 0,
                percentSetting: 30,
                percentCurrent: 30,
                speedMax: 3,
                speedSetting: 0,
                speedCurrent: 0,
            },
        }),
    );
    await aggregator.add(
        bridged(AirQualitySensorDevice, 'air', 'Air Quality', { airQuality: { airQuality: 1 } }),
    );
    await aggregator.add(
        bridged(SmokeCoAlarmDevice.with(VirtualSmokeCoAlarmServer), 'alarm', 'Hall Alarm', {
            smokeCoAlarm: {
                expressedState: 0,
                smokeState: 0,
                coState: 0,
                batteryAlert: 0,
                testInProgress: false,
                hardwareFaultAlert: false,
                endOfServiceAlert: 0,
            },
        }),
    );
    await aggregator.add(
        bridged(WaterLeakDetectorDevice, 'leak', 'Sink Leak', { booleanState: { stateValue: false } }),
    );
    await aggregator.add(
        bridged(FlowSensorDevice, 'flow', 'Main Flow', {
            flowMeasurement: { measuredValue: 5, minMeasuredValue: 0, maxMeasuredValue: 100 },
        }),
    );
    await aggregator.add(
        bridged(RoboticVacuumCleanerDevice.with(VirtualRvcOperationalStateServer), 'vacuum', 'Robot Vacuum', {
            rvcRunMode: {
                supportedModes: [
                    { label: 'Idle', mode: 0, modeTags: [{ value: 16384 }] },
                    { label: 'Cleaning', mode: 1, modeTags: [{ value: 16385 }] },
                ],
                currentMode: 0,
            },
            rvcOperationalState: {
                phaseList: [],
                currentPhase: null,
                operationalStateList: [
                    { operationalStateId: 0 },
                    { operationalStateId: 1 },
                    { operationalStateId: 2 },
                    { operationalStateId: 3 },
                    { operationalStateId: 64 },
                    { operationalStateId: 65 },
                    { operationalStateId: 66 },
                ],
                operationalState: 0,
                operationalError: { errorStateId: 0 },
            },
        }),
    );
    await aggregator.add(
        bridged(WaterValveDevice.with(VirtualValveServer), 'valve', 'Garden Valve', {
            valveConfigurationAndControl: {
                currentState: 0,
                targetState: 0,
                openDuration: null,
                defaultOpenDuration: null,
                remainingDuration: null,
            },
        }),
    );
    await aggregator.add(
        bridged(PumpDevice.with(PumpConfigurationAndControlServer.with('ConstantSpeed')), 'pump', 'Well Pump', {
            onOff: { onOff: false },
            pumpConfigurationAndControl: {
                effectiveOperationMode: 0,
                effectiveControlMode: 0,
                operationMode: 0,
                speed: 0,
                maxSpeed: 100,
            },
        }),
    );
    await aggregator.add(
        bridged(
            TemperatureControlledCabinetDevice.with(VirtualTemperatureControlServer),
            'fridge',
            'Fridge Cabinet',
            {
                temperatureControl: {
                    temperatureSetpoint: 400,
                    minTemperature: 200,
                    maxTemperature: 800,
                },
            },
        ),
    );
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
    await aggregator.add(
        bridged(DishwasherDevice.with(VirtualOperationalStateServer), 'washer', 'Dishwasher', {
            operationalState: stopped,
        }),
    );
    await aggregator.add(
        bridged(
            MicrowaveOvenDevice.with(VirtualMicrowaveServer),
            'microwave',
            'Microwave',
            {
                operationalState: stopped,
                microwaveOvenMode: {
                    supportedModes: [
                        { label: 'Normal', mode: 0, modeTags: [{ value: 16384 }] },
                        { label: 'Defrost', mode: 1, modeTags: [{ value: 16385 }] },
                    ],
                    currentMode: 0,
                },
                microwaveOvenControl: { cookTime: 60, maxCookTime: 600, powerSetting: 10, minPower: 1, maxPower: 10 },
            },
        ),
    );
    await aggregator.add(
        bridged(SpeakerDevice, 'speaker', 'Speaker', {
            onOff: { onOff: false },
            levelControl: { currentLevel: 64 },
        }),
    );
    await aggregator.add(
        bridged(ChimeDevice.with(VirtualChimeServer), 'chime', 'Doorbell', {
            chime: {
                installedChimeSounds: [{ chimeId: 0, name: 'Ding' }],
                selectedChime: 0,
                enabled: true,
            },
        }),
    );
    await aggregator.add(
        bridged(RainSensorDevice, 'rain', 'Rain', { booleanState: { stateValue: false } }),
    );
    await aggregator.add(
        bridged(ModeSelectDevice, 'mode', 'Fan Mode', {
            modeSelect: {
                description: 'Speed',
                supportedModes: [
                    { label: 'Auto', mode: 0, semanticTags: [] },
                    { label: 'Quick', mode: 1, semanticTags: [] },
                ],
                currentMode: 0,
            },
        }),
    );
    await aggregator.add(
        bridged(
            ElectricalMeterDevice.with(
                ElectricalPowerMeasurementServer.with('AlternatingCurrent'),
                ElectricalEnergyMeasurementServer.with('ImportedEnergy', 'CumulativeEnergy'),
            ),
            'meter',
            'Main Meter',
            {
            electricalPowerMeasurement: {
                powerMode: 0,
                numberOfMeasurementTypes: 1,
                activePower: 1230000,
                voltage: 230000,
                accuracy: [{
                    measurementType: 5,
                    measured: true,
                    minMeasuredValue: -10000000,
                    maxMeasuredValue: 10000000,
                    accuracyRanges: [{ rangeMin: -10000000, rangeMax: 10000000, fixedMin: 1000, fixedMax: 1000, fixedTypical: 1000 }],
                }],
            },
            electricalEnergyMeasurement: {
                accuracy: {
                    measurementType: 14,
                    measured: true,
                    minMeasuredValue: 0,
                    maxMeasuredValue: 100000000000,
                    accuracyRanges: [{ rangeMin: 0, rangeMax: 100000000000, fixedMin: 1000, fixedMax: 1000, fixedTypical: 1000 }],
                },
                cumulativeEnergyImported: { energy: 1500000 },
            },
        }),
    );
    await aggregator.add(
        bridged(EnergyEvseDevice.with(VirtualEnergyEvseServer), 'evse', 'Driveway Charger', {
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
        }),
    );
    await aggregator.add(
        bridged(ClosureDevice.with(VirtualClosureControlServer), 'gate', 'Driveway Gate', {
            descriptor: { tagList: [{ mfgCode: null, namespaceId: 1, tag: 0 }] },
            closureControl: {
                mainState: 0,
                currentErrorList: [],
                overallCurrentState: { position: 0, secureState: true },
                overallTargetState: { position: 0 },
            },
        }),
    );
    await aggregator.add(
        bridged(
            ClosurePanelDevice.with(VirtualClosureDimensionServer),
            'panel',
            'Blind Lift',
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
        ),
    );
    await aggregator.add(
        bridged(ElectricalEnergyTariffDevice.with(CommodityPriceServer), 'tariff', 'Grid Tariff', {
            descriptor: { tagList: [{ mfgCode: null, namespaceId: 19, tag: 0 }] },
            commodityPrice: {
                tariffUnit: 0,
                currency: { currency: 156, decimalPoints: 2 },
                currentPrice: {
                    periodStart: 1765152000,
                    periodEnd: null,
                    price: 56,
                    priceLevel: 1,
                    description: 'Off-peak',
                },
            },
        }),
    );
    await aggregator.add(
        bridged(ElectricalUtilityMeterDevice, 'utility', 'Utility Meter', {
            meterIdentification: {
                meterType: 0,
                pointOfDelivery: 'POD-1',
                meterSerialNumber: 'MTR-1',
                protocolVersion: '1.0',
            },
        }),
    );
    await aggregator.add(bridged(MeterReferencePointDevice, 'reference', 'Meter Point'));
    await aggregator.add(
        bridged(SoilSensorDevice, 'soil', 'Garden Soil', {
            soilMeasurement: {
                soilMoistureMeasuredValue: 32,
                soilMoistureMeasurementLimits: {
                    measurementType: 17,
                    measured: true,
                    minMeasuredValue: 0,
                    maxMeasuredValue: 100,
                    accuracyRanges: [{ rangeMin: 0, rangeMax: 100, percentMin: 1, percentMax: 5, percentTypical: 3 }],
                },
            },
        }),
    );
}

await node.start();

for (const [label, endpoint] of Object.entries(endpoints)) watch(endpoint, label);

const { qrPairingCode, manualPairingCode } = node.state.commissioning.pairingCodes;
emit('READY', {
    port,
    passcode,
    discriminator,
    qrPairingCode,
    manualPairingCode,
    commissioned: node.lifecycle.isCommissioned,
    endpoints: Object.fromEntries(Object.entries(endpoints).map(([k, e]) => [k, e.number])),
});

// 标准输入上的简单命令，测试用它在设备侧改状态（验证订阅上报）：
//   set <endpoint> <cluster> <json>      例：set temperature temperatureMeasurement {"measuredValue":2300}
//   quit
process.stdin.setEncoding('utf8');
let pending = '';
process.stdin.on('data', chunk => {
    pending += chunk;
    let nl;
    while ((nl = pending.indexOf('\n')) >= 0) {
        const line = pending.slice(0, nl).trim();
        pending = pending.slice(nl + 1);
        if (line) void command(line);
    }
});
process.stdin.on('end', () => {
    if (arg('exit-on-eof', '') === '1') void shutdown();
});

async function command(line) {
    const [verb, target, cluster, ...rest] = line.split(' ');
    try {
        if (verb === 'quit') return shutdown();
        if (verb === 'set') {
            const endpoint = endpoints[target];
            if (!endpoint) throw new Error(`no endpoint ${target}`);
            await endpoint.set({ [cluster]: JSON.parse(rest.join(' ')) });
            emit('DONE', { line });
            return;
        }
        throw new Error(`unknown command ${verb}`);
    } catch (e) {
        emit('ERROR', { line, message: String(e?.message ?? e) });
    }
}

let closing = false;
async function shutdown() {
    if (closing) return;
    closing = true;
    try {
        await node.close();
    } finally {
        process.exit(0);
    }
}
process.on('SIGINT', () => void shutdown());
process.on('SIGTERM', () => void shutdown());
