/*
 * qjstab - print QuickJS's own opcode table: id, name, size, fmt.
 * Built with DUMP_BYTECODE so opcode_info[] carries names.
 */
#include <stdio.h>
#include "quickjs.c"

int
main(void)
{
    int i, n;

    n = OP_COUNT + (OP_TEMP_END - OP_TEMP_START);
    printf("# %d opcodes, OP_COUNT=%d TEMP_START=%d TEMP_END=%d\n",
        n, OP_COUNT, OP_TEMP_START, OP_TEMP_END);
    for(i = 0; i < n; i++)
        printf("%d %s %d %d\n", i, opcode_info[i].name,
            opcode_info[i].size, opcode_info[i].fmt);
    return 0;
}
