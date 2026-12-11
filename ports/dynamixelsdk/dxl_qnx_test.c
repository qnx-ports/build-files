/* Smoke test for DynamixelSDK (C) on QNX 8: ping servo IDs 1..N over Dynamixel Protocol 2.0, read each one's
 * Present Position (address 132, 4 bytes) and do one Sync Read of all of them.
 * usage: dxl_qnx_test <device> [baud=1000000] [max_id=9]     e.g. dxl_qnx_test /dev/serusb1 */
#include <stdio.h>
#include <stdlib.h>

#include "dynamixel_sdk.h"

#define PROTOCOL 2.0
#define ADDR_PRESENT_POSITION 132

int main(int argc, char** argv) {
    if (argc < 2) { fprintf(stderr, "usage: %s <device> [baud] [max_id]\n", argv[0]); return 2; }
    int baud = argc > 2 ? atoi(argv[2]) : 1000000, max_id = argc > 3 ? atoi(argv[3]) : 9;
    int port = portHandler(argv[1]);
    packetHandler();
    if (!openPort(port) || !setBaudRate(port, baud)) { fprintf(stderr, "cannot open %s at %d\n", argv[1], baud); return 1; }
    int found = 0, read_ok = 0;
    uint8_t ids[253];
    for (int id = 1; id <= max_id; id++) {
        uint16_t model = pingGetModelNum(port, PROTOCOL, (uint8_t)id);
        if (getLastTxRxResult(port, PROTOCOL) != COMM_SUCCESS) { printf("id %d: no answer\n", id); continue; }
        uint32_t pos = read4ByteTxRx(port, PROTOCOL, (uint8_t)id, ADDR_PRESENT_POSITION);
        int ok = getLastTxRxResult(port, PROTOCOL) == COMM_SUCCESS;
        printf("id %d: model %u, present position %u%s\n", id, model, pos, ok ? "" : " (read failed)");
        ids[found++] = (uint8_t)id;
        read_ok += ok;
    }
    int group = groupSyncRead(port, PROTOCOL, ADDR_PRESENT_POSITION, 4), sync_ok = 0;
    for (int i = 0; i < found; i++) groupSyncReadAddParam(group, ids[i]);
    groupSyncReadTxRxPacket(group);
    if (getLastTxRxResult(port, PROTOCOL) == COMM_SUCCESS)
        for (int i = 0; i < found; i++) sync_ok += groupSyncReadIsAvailable(group, ids[i], ADDR_PRESENT_POSITION, 4);
    printf("%d/%d servos answered a ping, %d/%d single reads, %d/%d in one Sync Read\n", found, max_id, read_ok, found,
           sync_ok, found);
    closePort(port);
    return found > 0 && read_ok == found && sync_ok == found ? 0 : 1;
}
