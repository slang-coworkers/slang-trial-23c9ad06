// A `SubpassInput` / `SubpassInputMS` must be recoverable from `ResourceDescriptorHeap`
// indexing the same way textures and buffers are: indexing yields an
// `UntypedResourceHandle`, and the implicit conversion to the concrete resource type
// rides the resource-handle conversion machinery (`__IDynamicResourceCastable`).
// On the SPIR-V descriptor-heap path the subpass input is an image descriptor
// (`OpTypeImage ... SubpassData`) fetched from the heap with
// `OpUntypedAccessChainKHR` + `OpLoad`, never a buffer descriptor, and it must not
// carry `Binding` / `DescriptorSet` decorations.

//TEST:SIMPLE(filecheck=CHECK): -target spirv -entry main -stage fragment -profile spirv_1_6 -capability spvDescriptorHeapEXT -emit-spirv-directly
//TEST:SIMPLE(filecheck=CHECK): -target spirv-asm -entry main -stage fragment -profile spirv_1_6 -capability spvDescriptorHeapEXT -emit-spirv-directly

struct Push
{
    uint inputIndex;
    uint inputMSIndex;
};

[[vk::push_constant]]
ConstantBuffer<Push> push;

[shader("fragment")]
float4 main() : SV_Target
{
    SubpassInput<float4> input = ResourceDescriptorHeap[push.inputIndex];
    // The `DescriptorHandle` spelling must be legal too, and convert back through
    // the handle's implicit conversion.
    DescriptorHandle<SubpassInput<float4>> handle = ResourceDescriptorHeap[push.inputIndex];
    SubpassInput<float4> inputFromHandle = handle;
    SubpassInputMS<float4> inputMS = ResourceDescriptorHeap[push.inputMSIndex];
    return input.SubpassLoad() + inputFromHandle.SubpassLoad() + inputMS.SubpassLoad(0);
}

// The subpass-input image type needs the input-attachment capability, and the heap
// path needs the descriptor-heap extension pair.
// CHECK: OpCapability InputAttachment
// CHECK: OpCapability DescriptorHeapEXT
// CHECK: OpExtension "SPV_KHR_untyped_pointers"
// CHECK: OpExtension "SPV_EXT_descriptor_heap"

// The heap built-in backs the load; heap-sourced subpass inputs take no
// `Binding` / `DescriptorSet` decorations (those are for the conventional
// `[[vk::input_attachment_index]]` global form). The NOTs sit before the heap
// decoration so they cover the whole annotation block. The non-multisampled and
// multisampled subpass inputs each come from a heap load.
// CHECK-NOT: OpDecorate {{.*}} Binding
// CHECK-NOT: OpDecorate {{.*}} DescriptorSet
// CHECK: OpDecorate %slang_resourceHeap BuiltIn ResourceHeapEXT
// CHECK: OpTypeImage {{.*}} SubpassData 2 0 0 2 Unknown
// CHECK: OpTypeImage {{.*}} SubpassData 2 0 1 2 Unknown

// The load itself: untyped access chain into the heap, load the image, then read.
// CHECK: OpUntypedAccessChainKHR {{.*}} %slang_resourceHeap
// CHECK: OpLoad
// CHECK: OpImageRead
