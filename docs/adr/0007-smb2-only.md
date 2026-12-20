# 1.0 SMB 只做 SMB2/3

SMB 使用 AMSMB2。该库与 libsmb2 不支持 SMB1，因此 1.0 不提供 Force SMBv1。需要 SMB1 时另立实现。
