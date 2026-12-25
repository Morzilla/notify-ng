# SPDX-License-Identifier: CC0-1.0
find_package(Qt6 REQUIRED COMPONENTS Test)
add_executable(sorttest sorttest.cpp ../../cpp/ngsort.cpp ../../service/src/codes.cpp)
target_link_libraries(sorttest PRIVATE Qt6::Core Qt6::Test)
add_test(NAME sorttest COMMAND sorttest)
